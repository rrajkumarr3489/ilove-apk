import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'app_state.dart';
import 'bus/bus_repo.dart';
import 'theme.dart';

/// New Year greeting that plays on top of the home banner for 10 seconds (once each time the app is opened),
/// then fades away and the normal town slideshow continues.
///
/// When is it shown?  Settings key  Home.NewYear :  0 = never,  1 = always,  empty = automatically from 28 Dec to 6 Jan.
bool newYearActive() {
  final s = (repo.settings['Home.NewYear'] ?? '').trim();
  if (s == '0') return false;
  if (s == '1') return true;
  final n = DateTime.now();
  return (n.month == 12 && n.day >= 28) || (n.month == 1 && n.day <= 6);
}

int _greetingYear() {
  final n = DateTime.now();
  return n.month == 12 ? n.year + 1 : n.year;
}

class NewYearIntro extends StatefulWidget {
  /// The normal banner (slideshow). It keeps loading underneath; it starts moving when the greeting ends.
  final Widget child;
  final double height;
  final double radius;

  const NewYearIntro({super.key, required this.child, required this.height, this.radius = 18});

  @override
  State<NewYearIntro> createState() => _NewYearIntroState();
}

class _NewYearIntroState extends State<NewYearIntro> with SingleTickerProviderStateMixin {
  static bool _played = false; // only once for each app start, not every time the Home tab is shown
  static const _seconds = 10;

  late final AnimationController _c;
  bool _show = false;
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(seconds: _seconds));
    _show = !_played && newYearActive();
    _gone = !_show;
    if (_show) {
      _played = true;
      _c.addStatusListener((s) {
        if (s == AnimationStatus.completed) _finish();
      });
      _c.forward();
    }
  }

  void _finish() {
    if (!mounted || !_show) return;
    setState(() => _show = false); // fades out (AnimatedOpacity below), then the overlay is removed
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_gone) return widget.child;
    return Stack(children: [
      // the slideshow is paused while the greeting plays
      TickerMode(enabled: !_show, child: widget.child),
      Positioned.fill(
        child: IgnorePointer(
          ignoring: !_show,
          child: AnimatedOpacity(
            opacity: _show ? 1 : 0,
            duration: const Duration(milliseconds: 700),
            onEnd: () {
              if (!_show && mounted) setState(() => _gone = true);
            },
            child: GestureDetector(
              onTap: _finish, // a tap skips the greeting
              child: ClipRRect(
                borderRadius: BorderRadius.circular(widget.radius),
                child: _Greeting(controller: _c, year: _greetingYear()),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

class _Greeting extends StatelessWidget {
  final AnimationController controller;
  final int year;

  const _Greeting({required this.controller, required this.year});

  @override
  Widget build(BuildContext context) {
    // Light on purpose: the sky is one painter, the text is built once; only the year's opacity changes each frame.
    return RepaintBoundary(
      child: CustomPaint(
        painter: _SkyPainter(controller),
        child: ListenableBuilder(
          listenable: app,
          builder: (context, _) => LayoutBuilder(builder: (context, box) {
            final small = box.maxHeight < 200;
            return Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0x33FFFFFF),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0x66FFE28C), width: 1),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.favorite_rounded, size: 13, color: Color(0xFFFFD36E)),
                      const SizedBox(width: 6),
                      Text('I LOVE ARUPPUKOTTAI', style: ts(11, weight: FontWeight.w800, color: Colors.white)),
                    ]),
                  ),
                  _BlinkingYear(controller: controller, year: year, size: small ? 50 : 56),
                  Text(
                    app.tr('HAPPY NEW YEAR', 'இனிய புத்தாண்டு வாழ்த்துகள்'),
                    textAlign: TextAlign.center,
                    style: ts(app.lang == 'ta' ? 17 : 18, weight: FontWeight.w900, color: Colors.white, height: 1.15),
                  ),
                  Text(
                    app.lang == 'ta' ? 'HAPPY NEW YEAR' : 'இனிய புத்தாண்டு வாழ்த்துகள்',
                    textAlign: TextAlign.center,
                    style: ts(12, weight: FontWeight.w700, color: const Color(0xFFFFE9A8), height: 1.3),
                  ),
                  const SizedBox(height: 7),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(color: const Color(0x2EFFFFFF), borderRadius: BorderRadius.circular(14)),
                    child: Text(
                      app.tr('Bus · News · Jobs · Hospitals - all in our app. Share it with your family!',
                          'பேருந்து · செய்தி · வேலை · மருத்துவம் - எல்லாம் நம் ஆப்-இல். குடும்பத்துடன் பகிருங்கள்!'),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ts(11.5, weight: FontWeight.w700, color: Colors.white, height: 1.25),
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }
}

/// The year: gold, with a fixed glow, fades bright -> dim -> bright about 1.3 times a second.
class _BlinkingYear extends StatelessWidget {
  final AnimationController controller;
  final int year;
  final double size;

  const _BlinkingYear({required this.controller, required this.year, required this.size});

  @override
  Widget build(BuildContext context) {
    final text = Text(
      '$year',
      style: TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w900,
        height: 1.08,
        decoration: TextDecoration.none,
        foreground: Paint()
          ..shader = const LinearGradient(colors: [Color(0xFFFFF1B8), Color(0xFFFFC94D), Color(0xFFE8A22E)], begin: Alignment.topCenter, end: Alignment.bottomCenter)
              .createShader(Rect.fromLTWH(0, 0, size * 2.4, size * 1.1)),
        shadows: const [Shadow(color: Color(0x99FFC850), blurRadius: 14)],
      ),
    );
    return AnimatedBuilder(
      animation: controller,
      child: text,
      builder: (context, child) {
        final b = 0.5 + 0.5 * math.cos(controller.value * 10.0 * 2 * math.pi * 1.3);
        return Opacity(opacity: 0.3 + 0.7 * b, child: child);
      },
    );
  }
}

class _Burst {
  final double x, y, radius; // x,y = 0..1 of the banner, radius = fraction of the height
  final Color a, b;
  final double start;
  final List<double> ang;
  final List<double> spd;

  _Burst(this.x, this.y, this.radius, this.a, this.b, this.start, this.ang, this.spd);
}

/// Night sky: stars, fireworks and a string of blinking lights. All the numbers are made once.
class _SkyPainter extends CustomPainter {
  final AnimationController c;

  _SkyPainter(this.c) : super(repaint: c);

  static const _colors = [Color(0xFFFFD36E), Color(0xFFFF6FA5), Color(0xFF6FE3FF), Color(0xFFFFFFFF), Color(0xFFB69CFF), Color(0xFF7CFFB2)];
  static const _n = 22; // sparks in one firework

  static final List<Offset> _starsA = _stars(1);
  static final List<Offset> _starsB = _stars(2);
  static List<Offset> _stars(int seed) {
    final r = math.Random(seed * 31);
    return List.generate(20, (_) => Offset(r.nextDouble(), r.nextDouble() * 0.8));
  }

  static final List<_Burst> _bursts = List.generate(7, (i) {
    final r = math.Random(100 + i * 13);
    return _Burst(
      0.12 + 0.76 * r.nextDouble(),
      0.2 + 0.35 * r.nextDouble(),
      0.4 + 0.18 * r.nextDouble(),
      _colors[i % _colors.length],
      _colors[(i + 2) % _colors.length],
      i * 1.3,
      List.generate(_n, (k) => (k / _n) * 6.2832 + r.nextDouble() * 0.2),
      List.generate(_n, (k) => 0.65 + 0.35 * r.nextDouble()),
    );
  });

  Size? _sz;
  Paint? _bg;
  final Paint _p = Paint();
  final Paint _pts = Paint()..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    final t = c.value * 10.0;
    if (_sz != size) {
      _sz = size;
      final rect = Offset.zero & size;
      _bg = Paint()
        ..shader = const LinearGradient(colors: [Color(0xFF0B2447), Color(0xFF1D5282), Color(0xFF2B6FB0)], begin: Alignment.topCenter, end: Alignment.bottomCenter).createShader(rect);
    }
    canvas.drawRect(Offset.zero & size, _bg!);

    // stars: two groups twinkling one after the other
    _pts.strokeWidth = 2.2;
    final tw = 0.5 + 0.5 * math.sin(t * 3);
    _pts.color = Color.fromRGBO(255, 255, 255, 0.25 + 0.6 * tw);
    canvas.drawPoints(ui.PointMode.points, [for (final o in _starsA) Offset(o.dx * size.width, o.dy * size.height)], _pts);
    _pts.color = Color.fromRGBO(255, 255, 255, 0.25 + 0.6 * (1 - tw));
    canvas.drawPoints(ui.PointMode.points, [for (final o in _starsB) Offset(o.dx * size.width, o.dy * size.height)], _pts);

    // fireworks (each lives 1.9 s, only one or two are on screen at a time)
    for (final b in _bursts) {
      final age = (t - b.start) / 1.9;
      if (age < 0 || age > 1) continue;
      final e = Curves.easeOutCubic.transform(age);
      final fade = ((1 - age) * (age < 0.08 ? age / 0.08 : 1)).clamp(0.0, 1.0);
      final fall = age * age * size.height * 0.16;
      final ra = b.radius * size.height * e;
      final pa = <Offset>[], pb = <Offset>[];
      for (var k = 0; k < _n; k++) {
        final o = Offset(b.x * size.width + math.cos(b.ang[k]) * ra * b.spd[k], b.y * size.height + math.sin(b.ang[k]) * ra * b.spd[k] + fall);
        (k.isEven ? pa : pb).add(o);
      }
      _pts.strokeWidth = 4.2 * (1 - age * 0.45);
      _pts.color = b.a.withOpacity(fade);
      canvas.drawPoints(ui.PointMode.points, pa, _pts);
      _pts.color = b.b.withOpacity(fade);
      canvas.drawPoints(ui.PointMode.points, pb, _pts);
    }

    // blinking lights on the top and bottom edge
    const bulbs = 20;
    final step = (t * 2.2).floor();
    for (var side = 0; side < 2; side++) {
      final y = side == 0 ? 5.0 : size.height - 6.0;
      for (var i = 0; i < bulbs; i++) {
        final on = (step + i + side) % 3 == 0;
        _p.color = _colors[i % _colors.length].withOpacity(on ? 1 : 0.3);
        canvas.drawCircle(Offset((i + 0.5) * size.width / bulbs, y), on ? 3.2 : 2.2, _p);
      }
    }

    // thin gold countdown line (10 s)
    _p.color = const Color(0xCCFFD36E);
    canvas.drawRect(Rect.fromLTWH(0, size.height - 2.5, size.width * (1 - c.value), 2.5), _p);
  }

  @override
  bool shouldRepaint(covariant _SkyPainter old) => false;
}
