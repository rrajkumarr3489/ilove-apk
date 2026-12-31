import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:http/http.dart' as http;

import 'app_state.dart';
import 'bus/bus_repo.dart';
import 'theme.dart';

/// The home banner as a "video": famous places of Aruppukottai, three photos per place blended into one panorama,
/// the place name in Tamil + English below, and a soft wipe + golden light when the place changes.
///
/// Everything comes from the media folder of the server:
///   media/slides/slides.json   (the list; see media/slides/README.txt)
///   media/slides/<picture>.jpg (the pictures named in slides.json)
/// While it loads (or when the list is missing / there is no internet) [fallback] is shown instead.
class HomeSlideshow extends StatefulWidget {
  final Widget fallback;
  final double radius;

  const HomeSlideshow({super.key, required this.fallback, this.radius = 18});

  @override
  State<HomeSlideshow> createState() => _HomeSlideshowState();
}

class _Slide {
  final String ta;
  final String en;
  final String left;
  final String center;
  final String right;
  final String image; // a ready-made banner (title already inside the picture)
  final double hold; // how long this slide stays (ms); 0 = the common value of the list
  final bool sparkle; // fireworks glow + twinkling stars on top of a ready-made banner (New Year)

  const _Slide({this.ta = '', this.en = '', this.left = '', this.center = '', this.right = '', this.image = '', this.hold = 0, this.sparkle = false});

  bool get full => image.isNotEmpty;
  List<String> get files => full ? [image] : [left, center, right];
}

const double _kRow = 0.74; // share of the height used by the photos; the rest is the title strip

class _HomeSlideshowState extends State<HomeSlideshow> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  List<_Slide> _slides = [];
  double _hold = 2000;

  /// How long the slide on the screen stays: its own "hold" if slides.json gives one, else the common value.
  double get _curHold {
    if (_index >= 0 && _index < _slides.length && _slides[_index].hold > 0) return _slides[_index].hold;
    return _hold;
  }
  double _trans = 950;
  final Map<int, List<ui.Image>> _imgs = {};
  final Set<int> _loading = {};
  final Set<int> _bad = {};
  int _index = 0;
  bool _transition = false;
  double _clock = 0;
  bool _paused = false;
  bool _ready = false;
  bool _deckStarted = false;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_tick);
    repo.addListener(_onRepo);
    _onRepo();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    repo.removeListener(_onRepo);
    _ticker.dispose();
    _frame.dispose();
    for (final l in _imgs.values) {
      for (final i in l) {
        i.dispose();
      }
    }
    _imgs.clear();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final on = state == AppLifecycleState.resumed;
    if (_ticker.isActive) _ticker.muted = !on;
    if (on) _last = Duration.zero;
  }

  String get _folder {
    var f = (repo.settings['Home.SlidesFolder'] ?? 'slides').trim();
    if (f.isEmpty) f = 'slides';
    while (f.endsWith('/')) {
      f = f.substring(0, f.length - 1);
    }
    return f;
  }

  void _onRepo() {
    if (_deckStarted) return;
    if ((repo.settings['Home.Slides'] ?? '').trim() == '0') return;
    // the media address arrives with the server settings
    if (repo.mediaUrl('$_folder/slides.json') == null) return;
    _deckStarted = true;
    _loadDeck();
  }

  Future<void> _loadDeck() async {
    String? text;
    // slides.json; if the web host refuses .json files, a copy named slides.txt works too
    for (final name in const ['slides.json', 'slides.txt']) {
      final u = repo.mediaUrl('$_folder/$name');
      if (u == null) continue;
      try {
        final r = await http.get(Uri.parse(u)).timeout(const Duration(seconds: 10));
        if (r.statusCode == 200 && r.bodyBytes.isNotEmpty) {
          final t = utf8.decode(r.bodyBytes);
          if (jsonDecode(t) is Map) {
            text = t;
            await app.setString('slides.json', t);
            break;
          }
        }
      } catch (_) {}
    }
    text ??= app.getString('slides.json');
    if (text == null || !mounted) {
      _deckStarted = false;
      return;
    }
    try {
      final d = jsonDecode(text);
      if (d is! Map) return;
      final list = <_Slide>[];
      for (final e in (d['slides'] is List ? d['slides'] as List : const [])) {
        if (e is! Map) continue;
        String s(String k) => (e[k] ?? '').toString().trim();
        // optional dates (yyyy-mm-dd): the slide is shown only from "from" to "to" (both days included)
        final today = DateTime.now();
        final day = DateTime(today.year, today.month, today.day);
        final from = DateTime.tryParse(s('from'));
        final to = DateTime.tryParse(s('to'));
        if ((from != null && day.isBefore(from)) || (to != null && day.isAfter(to))) continue;
        final image = s('image');
        final hold = ((e['hold'] as num?) ?? 0).toDouble().clamp(0, 30000).toDouble();
        if (image.isNotEmpty) {
          list.add(_Slide(image: image, hold: hold, sparkle: e['sparkle'] == true));
        } else if (s('left').isNotEmpty && s('center').isNotEmpty && s('right').isNotEmpty) {
          list.add(_Slide(ta: s('ta'), en: s('en'), left: s('left'), center: s('center'), right: s('right'), hold: hold));
        }
      }
      if (list.isEmpty) return;
      _slides = list;
      _hold = ((d['hold'] as num?) ?? 2000).toDouble().clamp(800, 20000).toDouble();
      _trans = ((d['transition'] as num?) ?? 950).toDouble().clamp(300, 4000).toDouble();
    } catch (_) {
      return;
    }
    _start();
  }

  Future<void> _start() async {
    for (var t = 0; t < _slides.length; t++) {
      await _ensure(_index);
      if (!mounted) return;
      if (_imgs.containsKey(_index)) break;
      _index = _next(_index);
    }
    if (!_imgs.containsKey(_index)) {
      _bad.clear();
      _deckStarted = false;
      return;
    }
    setState(() => _ready = true);
    _last = Duration.zero;
    _ticker.start();
    _ensure(_next(_index));
  }

  int _next(int from) {
    for (var k = 1; k <= _slides.length; k++) {
      final i = (from + k) % _slides.length;
      if (!_bad.contains(i)) return i;
    }
    return from;
  }

  Future<void> _ensure(int n) async {
    if (_slides.isEmpty || _imgs.containsKey(n) || _loading.contains(n) || _bad.contains(n)) return;
    _loading.add(n);
    try {
      final out = <ui.Image>[];
      for (final f in _slides[n].files) {
        final url = repo.mediaUrl('$_folder/$f');
        if (url == null) throw StateError('no media address');
        out.add(await _loadImage(url));
      }
      if (!mounted) {
        for (final i in out) {
          i.dispose();
        }
        return;
      }
      _imgs[n] = out;
    } catch (_) {
      _bad.add(n);
    } finally {
      _loading.remove(n);
    }
  }

  Future<ui.Image> _loadImage(String url) {
    final c = Completer<ui.Image>();
    final stream = CachedNetworkImageProvider(url).resolve(ImageConfiguration.empty);
    late ImageStreamListener l;
    l = ImageStreamListener((info, _) {
      if (!c.isCompleted) c.complete(info.image.clone());
      stream.removeListener(l);
    }, onError: (e, st) {
      if (!c.isCompleted) c.completeError(e);
      stream.removeListener(l);
    });
    stream.addListener(l);
    return c.future.timeout(const Duration(seconds: 25));
  }

  void _tick(Duration d) {
    final dt = _last == Duration.zero ? 0.0 : math.min(100.0, (d - _last).inMicroseconds / 1000.0);
    _last = d;
    if (!_paused && _imgs.containsKey(_index)) {
      _clock += dt;
      final n = _next(_index);
      if (!_transition && _clock >= _curHold) {
        if (n != _index && _imgs.containsKey(n)) {
          _transition = true;
          _clock = 0;
        } else {
          _clock = _curHold;
          _ensure(n);
        }
      } else if (_transition && _clock >= _trans) {
        _index = n;
        _transition = false;
        _clock = 0;
        _release();
        _ensure(_next(_index));
      }
    }
    _frame.value++;
  }

  /// Keep only the picture on screen and the next one in memory.
  void _release() {
    final keep = {_index, _next(_index)};
    final drop = _imgs.keys.where((k) => !keep.contains(k)).toList();
    for (final k in drop) {
      for (final i in _imgs.remove(k)!) {
        i.dispose();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return widget.fallback;
    return GestureDetector(
      onTap: () => setState(() => _paused = !_paused),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.radius),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: _SlidePainter(this), size: Size.infinite),
              if (_paused)
                const Positioned(
                  top: 8,
                  right: 8,
                  child: CircleAvatar(radius: 14, backgroundColor: Color(0x99000000), child: Icon(Icons.pause_rounded, size: 18, color: Colors.white)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------- drawing

double _ease(double t) {
  t = t.clamp(0.0, 1.0).toDouble();
  return t * t * (3 - 2 * t);
}

final Paint _imgPaint = Paint()..filterQuality = FilterQuality.medium;

class _SlidePainter extends CustomPainter {
  final _HomeSlideshowState st;

  _SlidePainter(this.st) : super(repaint: st._frame);

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;

  @override
  void paint(Canvas canvas, Size size) {
    if (st._slides.isEmpty) return;
    final cur = st._imgs[st._index];
    if (cur == null) return;
    canvas.clipRect(Offset.zero & size);
    final from = st._slides[st._index];
    final n = st._next(st._index);
    final to = st._slides[n];
    final toImgs = st._imgs[n];
    if (st._transition && toImgs != null && n != st._index) {
      _transition(canvas, size, from, cur, to, toImgs, (st._clock / st._trans).clamp(0.0, 1.0).toDouble(), st._index % 4);
    } else {
      _row(canvas, size, from, cur);
      if (!from.full) _caption(canvas, size, from, 1, 0, 1);
      if (from.full && from.sparkle) _sparkle(canvas, size, st._clock);
      _light(canvas, size, (st._clock / st._curHold).clamp(0.0, 1.0).toDouble(), 1.0, from.full ? size.height : size.height * _kRow, !from.full);
    }
  }

  // ---- New Year sparkle: the fireworks of the picture glow / flash one after the other and the stars twinkle

  // firework centres of newyear_banner.jpg as a share of its width / height
  static const List<Offset> _fw = [
    Offset(0.139, 0.26), Offset(0.867, 0.23), Offset(0.456, 0.17), Offset(0.711, 0.42), Offset(0.261, 0.52), Offset(0.917, 0.64), Offset(0.061, 0.70),
  ];
  static const List<Color> _fwCol = [Color(0xFFFFD36E), Color(0xFFFF6FA5), Color(0xFF6FE3FF), Color(0xFFFFFFFF), Color(0xFFB69CFF), Color(0xFF7CFFB2), Color(0xFFFFD36E)];
  static final List<Offset> _twinkA = _twinkle(5), _twinkB = _twinkle(9);
  static List<Offset> _twinkle(int seed) {
    final r = math.Random(seed);
    return List.generate(16, (_) => Offset(r.nextDouble(), r.nextDouble() * 0.62));
  }

  static final Paint _spPaint = Paint();
  static final Paint _spPts = Paint()..strokeCap = StrokeCap.round;

  static void _sparkle(Canvas c, Size s, double ms) {
    final t = ms / 1000.0;
    final w = s.width, h = s.height;
    for (var i = 0; i < _fw.length; i++) {
      // each firework flashes about once every 1.4 s, one after the other
      final ph = (t / 1.4 - i * 0.17) % 1.0;
      final flash = ph < 0.35 ? math.sin(ph / 0.35 * math.pi) : 0.0; // 0..1..0 then rests
      final glow = 0.10 + 0.55 * flash;
      final ctr = Offset(_fw[i].dx * w, _fw[i].dy * h);
      final rad = h * (0.20 + 0.10 * flash);
      _spPaint.shader = ui.Gradient.radial(ctr, rad, [_fwCol[i].withOpacity(glow), _fwCol[i].withOpacity(0)]);
      c.drawCircle(ctr, rad, _spPaint);
      _spPaint.shader = null;
      if (flash > 0.2) {
        _spPaint.color = Colors.white.withOpacity(flash.clamp(0.0, 1.0).toDouble());
        c.drawCircle(ctr, h * 0.022 * (0.6 + flash), _spPaint);
      }
    }
    final tw = 0.5 + 0.5 * math.sin(t * 4.5);
    _spPts.strokeWidth = math.max(1.6, h * 0.016);
    _spPts.color = Colors.white.withOpacity(0.15 + 0.85 * tw);
    c.drawPoints(ui.PointMode.points, [for (final o in _twinkA) Offset(o.dx * w, o.dy * h)], _spPts);
    _spPts.color = Colors.white.withOpacity(0.15 + 0.85 * (1 - tw));
    c.drawPoints(ui.PointMode.points, [for (final o in _twinkB) Offset(o.dx * w, o.dy * h)], _spPts);
  }

  // ---- helpers

  static bool _warm(_Slide s) => s.en.contains('Hotel') || s.en.contains('Mittai');

  static List<Color> _palette(_Slide s) =>
      _warm(s) ? const [Color(0xFF3E1B12), Color(0xFFA86C32)] : const [Color(0xFF0A2C50), Color(0xFF174B78)];

  static void _cover(Canvas c, ui.Image img, Rect dst) {
    final s = math.max(dst.width / img.width, dst.height / img.height);
    final sw = dst.width / s, sh = dst.height / s;
    c.drawImageRect(img, Rect.fromLTWH((img.width - sw) / 2, (img.height - sh) / 2, sw, sh), dst, _imgPaint);
  }

  static void _contain(Canvas c, ui.Image img, Rect dst) {
    final s = math.min(dst.width / img.width, dst.height / img.height);
    final dw = img.width * s, dh = img.height * s;
    final r = Rect.fromLTWH(dst.left + (dst.width - dw) / 2, dst.top + (dst.height - dh) / 2, dw, dh);
    c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), r, _imgPaint);
  }

  static void _blend(Canvas c, ui.Image img, Rect r, double left, double right, bool full) {
    if (r.width <= 0 || r.height <= 0) return;
    c.saveLayer(r, Paint());
    if (full) {
      _contain(c, img, r);
    } else {
      _cover(c, img, r);
    }
    final a = math.min(0.49, left > 0 ? left : 0.001);
    final b = math.max(0.51, 1 - (right > 0 ? right : 0.001));
    final p = Paint()
      ..blendMode = BlendMode.dstIn
      ..shader = ui.Gradient.linear(
        Offset(r.left, 0),
        Offset(r.right, 0),
        [
          left > 0 ? const Color(0x00000000) : const Color(0xFF000000),
          const Color(0xFF000000),
          const Color(0xFF000000),
          right > 0 ? const Color(0x00000000) : const Color(0xFF000000),
        ],
        [0, a, b, 1],
      );
    c.drawRect(r, p);
    c.restore();
  }

  /// The photo part of a slide (without the title strip).
  void _row(Canvas c, Size s, _Slide sl, List<ui.Image> im) {
    final w = s.width, h = s.height;
    if (sl.full) {
      _cover(c, im[0], Rect.fromLTWH(0, 0, w, h));
      return;
    }
    final rowH = h * _kRow;
    final pal = _palette(sl);
    c.drawRect(
      Rect.fromLTWH(0, 0, w, rowH),
      Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(w, rowH), [pal[0], pal[1]]),
    );
    final main = im[1];
    final sc = math.min(rowH / main.height, (w * .82) / main.width);
    final mw = main.width * sc, mh = main.height * sc;
    final mx = (w - mw) / 2, my = (rowH - mh) / 2;
    final overlap = math.min(w * .10, mw * .22);
    _cover(c, main, Rect.fromLTWH(0, 0, w, rowH));
    _blend(c, im[0], Rect.fromLTWH(0, 0, (mx + overlap).ceilToDouble(), rowH), 0, .27, false);
    final rx = (mx + mw - overlap).floorToDouble();
    _blend(c, im[2], Rect.fromLTWH(rx, 0, (w - rx).ceilToDouble(), rowH), .27, 0, false);
    _blend(c, main, Rect.fromLTWH(mx, my, mw, mh), .055, .055, true);
    final fh = math.min(32.0, h * .08);
    c.drawRect(
      Rect.fromLTWH(0, rowH - fh, w, fh),
      Paint()..shader = ui.Gradient.linear(Offset(0, rowH - fh), Offset(0, rowH), [pal[0].withAlpha(0), pal[0]]),
    );
  }

  void _titleBg(Canvas c, Size s, _Slide sl, double alpha) {
    if (alpha <= 0.001) return;
    final w = s.width, h = s.height, y = h * _kRow;
    final pal = _palette(sl);
    c.drawRect(
      Rect.fromLTWH(0, y, w, h - y),
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, y), Offset(w, h), [
          pal[0].withOpacity(alpha),
          pal[1].withOpacity(alpha),
          pal[0].withOpacity(alpha),
        ], [0, .5, 1]),
    );
    c.drawRect(
      Rect.fromLTWH(0, y, w, math.max(1.0, h * .006)),
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(w, 0), [
          const Color(0x00DCAF58),
          const Color(0xFFE9C680).withOpacity(alpha),
          const Color(0x00DCAF58),
        ], [0, .5, 1]),
    );
  }

  void _text(Canvas c, double w, String text, double cy, double fs, FontWeight weight, Color color) {
    if (text.isEmpty) return;
    var f = fs;
    TextPainter tp;
    while (true) {
      tp = TextPainter(
        text: TextSpan(text: text, style: ts(f, weight: weight, color: color)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      if (tp.width <= w * .90 || f <= 8) break;
      f -= 0.5;
    }
    tp.paint(c, Offset((w - tp.width) / 2, cy - tp.height / 2));
  }

  /// Title strip: background + Tamil and English names. [alpha] fades the letters, [offset] moves them a little.
  void _caption(Canvas c, Size s, _Slide sl, double alpha, double offset, double bgAlpha) {
    _titleBg(c, s, sl, bgAlpha);
    if (alpha <= 0.001) return;
    final w = s.width, h = s.height, y = h * _kRow, th = h - y;
    final ta = (th * .36).clamp(12.0, 20.0).toDouble();
    final en = (th * .22).clamp(9.0, 13.0).toDouble();
    _text(c, w, sl.ta, y + th * .37 + offset, ta, FontWeight.w700, const Color(0xFFFFE0A1).withOpacity(alpha));
    _text(c, w, sl.en, y + th * .76 + offset, en, FontWeight.w600, Colors.white.withOpacity(alpha));
  }

  void _light(Canvas c, Size s, double p, double strength, double row, bool glint) {
    final w = s.width;
    final e = _ease(p);
    final x = (w * 1.34) * e - w * .17;
    final half = math.max(18.0, w * .11);
    final a = math.sin(math.pi * p) * strength;
    if (a <= 0.002) return;
    c.drawRect(
      Rect.fromLTWH(0, 0, w, row),
      Paint()
        ..shader = ui.Gradient.linear(Offset(x - half, 0), Offset(x + half, row * .27), [
          const Color(0x00FFE6A8),
          Color.fromRGBO(255, 237, 195, .035 * a),
          Color.fromRGBO(255, 244, 219, .105 * a),
          Color.fromRGBO(255, 232, 176, .035 * a),
          const Color(0x00FFE6A8),
        ], [0, .48, .54, .64, 1]),
    );
    if (glint) {
      c.drawRect(
        Rect.fromLTWH(0, row, w, math.max(1.0, s.height * .006)),
        Paint()
          ..shader = ui.Gradient.linear(Offset(x - half, 0), Offset(x + half, 0), [
            const Color(0x00FFDD8F),
            Color.fromRGBO(255, 230, 166, .82 * a),
            const Color(0x00FFDD8F),
          ], [0, .5, 1]),
      );
    }
  }

  /// Wipe mask on [r]: what the mask keeps is the new picture. Four styles, one after another.
  void _mask(Canvas c, Rect r, double p, int mode) {
    final w = r.width, h = r.height;
    final e = _ease(p);
    const f = .065;
    final cut = -f + e * (1 + 2 * f);
    final paint = Paint()..blendMode = BlendMode.dstIn;
    if (mode == 2) {
      final radius = math.max(.001, -.08 + e * .90);
      final inner = math.max(0.0, (radius - .035) / (radius + .08));
      c.save();
      c.translate(r.left, r.top);
      c.scale(w, h);
      paint.shader = ui.Gradient.radial(const Offset(.5, .5), radius + .08, const [Color(0xFF000000), Color(0xFF000000), Color(0x00000000)], [0, inner, 1]);
      c.drawRect(const Rect.fromLTRB(0, 0, 1, 1), paint);
      c.restore();
      return;
    }
    Offset a, b;
    if (mode == 1) {
      a = Offset(0, h);
      b = const Offset(0, 0);
    } else if (mode == 3) {
      a = Offset(w, h * .82);
      b = Offset(0, h * .18);
    } else {
      a = Offset(0, h * .18);
      b = Offset(w, h * .82);
    }
    final lo = (cut - f).clamp(0.0, 1.0).toDouble();
    final hi = (cut + f).clamp(0.0, 1.0).toDouble();
    if (hi <= 0) {
      paint.color = const Color(0x00000000);
      c.drawRect(r, paint);
      return;
    }
    if (lo >= 1) return;
    double alpha(double x) => ((cut + f - x) / (2 * f)).clamp(0.0, 1.0).toDouble();
    final colors = <Color>[Color.fromRGBO(0, 0, 0, alpha(0))];
    final stops = <double>[0];
    if (lo > 0 && lo < 1) {
      colors.add(const Color(0xFF000000));
      stops.add(lo);
    }
    if (hi > 0 && hi < 1) {
      colors.add(const Color(0x00000000));
      stops.add(hi);
    }
    colors.add(Color.fromRGBO(0, 0, 0, alpha(1)));
    stops.add(1);
    paint.shader = ui.Gradient.linear(a + r.topLeft, b + r.topLeft, colors, stops);
    c.drawRect(r, paint);
  }

  void _transition(Canvas c, Size s, _Slide from, List<ui.Image> fi, _Slide to, List<ui.Image> ti, double p, int mode) {
    final w = s.width, h = s.height;
    if (from.full || to.full) {
      // a ready-made banner is involved: the whole picture is revealed
      _row(c, s, from, fi);
      if (!from.full) _caption(c, s, from, 1, 0, 1);
      final all = Offset.zero & s;
      c.saveLayer(all, Paint());
      _row(c, s, to, ti);
      if (!to.full) _caption(c, s, to, 1, 0, 1);
      _mask(c, all, p, mode);
      c.restore();
      _light(c, s, p, .64, h, false);
      return;
    }
    final row = Rect.fromLTWH(0, 0, w, h * _kRow);
    _row(c, s, from, fi);
    c.saveLayer(row, Paint());
    _row(c, s, to, ti);
    _mask(c, row, p, mode);
    c.restore();
    final incoming = p >= .5;
    final entry = incoming ? to : from;
    final textOpacity = incoming ? _ease((p - .5) / .29) : 1 - _ease((p - .22) / .28);
    _titleBg(c, s, from, 1);
    _titleBg(c, s, to, _ease(p));
    final th = h - h * _kRow;
    final drift = (incoming ? 1 : -1) * (1 - textOpacity) * math.min(9.0, th * .10);
    _caption(c, s, entry, textOpacity, drift, 0);
    _light(c, s, p, .64, row.height, true);
  }
}
