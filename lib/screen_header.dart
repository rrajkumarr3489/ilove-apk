import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// Height of the header on every screen (below the status bar). Change it here and all screens follow.
const double kScreenHeaderH = 148;

/// One entry per kind of screen. To add a new screen: add a value here, a colour set in [_look] and a painter in [_art].
enum HeaderKind { bus, train, rides, homeServices, news, jobs, inbox, report, services, favorites, settings, myReports, wallet, assistant }

class _Look {
  final Color top;
  final Color bottom;
  final Color title;
  final Color sub;
  const _Look(this.top, this.bottom, this.title, this.sub);
}

_Look _look(HeaderKind k) {
  switch (k) {
    case HeaderKind.bus:
      return const _Look(Color(0xFFD2E2FB), Color(0xFFEBF3FF), Color(0xFF173F94), Color(0xFF28509F));
    case HeaderKind.train:
      return const _Look(Color(0xFFDADEF5), Color(0xFFEFF1FC), Color(0xFF303F9F), Color(0xFF3949AB));
    case HeaderKind.rides:
      return const _Look(Color(0xFFCDEEF3), Color(0xFFE8F8FA), Color(0xFF006064), Color(0xFF00747A));
    case HeaderKind.homeServices:
      return const _Look(Color(0xFFFDDFC0), Color(0xFFFFF2E3), Color(0xFF8A3B00), Color(0xFF9A4A0C));
    case HeaderKind.news:
      return const _Look(Color(0xFFFCE9B0), Color(0xFFFFF6DB), Color(0xFF7A4B00), Color(0xFF8A5A0A));
    case HeaderKind.jobs:
      return const _Look(Color(0xFFE6D9D2), Color(0xFFF6F0EC), Color(0xFF4E342E), Color(0xFF5D4037));
    case HeaderKind.inbox:
      return const _Look(Color(0xFFFBE7B8), Color(0xFFFFF7E3), Color(0xFF7A4B00), Color(0xFF8A5A0A));
    case HeaderKind.report:
      return const _Look(Color(0xFFFCDDD3), Color(0xFFFFF1EC), Color(0xFF9A2A12), Color(0xFFA23A22));
    case HeaderKind.services:
      return const _Look(Color(0xFFD2E2FB), Color(0xFFEBF3FF), Color(0xFF173F94), Color(0xFF28509F));
    case HeaderKind.favorites:
      return const _Look(Color(0xFFFBD9E5), Color(0xFFFFF1F5), Color(0xFF8E1B4A), Color(0xFF9C2C5A));
    case HeaderKind.settings:
      return const _Look(Color(0xFFD5EEEB), Color(0xFFF0FAF9), Color(0xFF0B5F5A), Color(0xFF14706A));
    case HeaderKind.myReports:
      return const _Look(Color(0xFFE3DAF8), Color(0xFFF5F1FD), Color(0xFF3E2A8C), Color(0xFF4A3A98));
    case HeaderKind.assistant:
      return const _Look(Color(0xFFE8D9FB), Color(0xFFF7F0FE), Color(0xFF5B1FA6), Color(0xFF6A2DB5));
    case HeaderKind.wallet:
      return const _Look(Color(0xFFD3EBE6), Color(0xFFEAF6F3), Color(0xFF176355), Color(0xFF1F7A68));
  }
}

/// Round white button used in the header (list, share, favourite...).
class HeaderButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final Color? color;

  const HeaderButton({super.key, required this.icon, required this.onTap, this.tooltip, this.color});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip ?? '',
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: Colors.black.withAlpha(24), blurRadius: 8, offset: const Offset(0, 2))],
          ),
          child: Icon(icon, color: color ?? kInk, size: 22),
        ),
      ),
    );
  }
}

/// Height of the header when it is collapsed (below the status bar): back button + one-line title + buttons.
const double kHeaderMinH = 60;

/// Same header on every service screen: back button, language/extra buttons, big title + one line, and a moving picture.
/// When the page is scrolled it shrinks into a small bar that stays at the top (the status bar never overlaps the content):
///  - inside a [HeaderList] the header is part of the scroll view and shrinks exactly with the scroll,
///  - inside a [HeaderColumn] (header on top, list below) it shrinks when the list is scrolled down and opens again at the top.
class ScreenHeader extends StatefulWidget {
  final HeaderKind kind;
  final String title;
  final String? subtitle;
  final List<Widget> trailing;
  final bool showBack;

  /// 0 = full header, 1 = small bar. Null = follow the nearest [HeaderColumn] (or stay full).
  final double? collapse;

  const ScreenHeader({super.key, required this.kind, required this.title, this.subtitle, this.trailing = const [], this.showBack = true, this.collapse});

  ScreenHeader withCollapse(double c) => ScreenHeader(key: key, kind: kind, title: title, subtitle: subtitle, trailing: trailing, showBack: showBack, collapse: c);

  @override
  State<ScreenHeader> createState() => _ScreenHeaderState();
}

class _ScreenHeaderState extends State<ScreenHeader> with TickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 24))..repeat();
  late final AnimationController _k = AnimationController(vsync: this, duration: const Duration(milliseconds: 240));
  String _fitKey = '';
  (double, double) _fitVal = (13, 10);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final n = HeaderScope.of(context);
    if (widget.collapse == null && n != null) {
      _k.animateTo(n.value ? 1.0 : 0.0, curve: Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    _k.dispose();
    super.dispose();
  }

  /// Picks font sizes so the title + subtitle always fit in [avail] height and never reach the back button.
  (double, double) _fit(String title, String sub, double width, double avail) {
    double h(String t, double size, FontWeight w, int lines) {
      if (t.isEmpty) return 0;
      final tp = TextPainter(text: TextSpan(text: t, style: ts(size, weight: w, height: 1.3)), maxLines: lines, textDirection: TextDirection.ltr)..layout(maxWidth: width);
      return tp.didExceedMaxLines ? 9999 : tp.height;
    }

    for (var t = 20.0; t >= 13; t -= 1) {
      final th = h(title, t, FontWeight.w700, 2);
      if (th > avail) continue;
      for (var s = 12.0; s >= 10; s -= 0.5) {
        final sh = sub.isEmpty ? 0 : h(sub, s, FontWeight.w500, 2);
        if (th + (sub.isEmpty ? 0 : 3) + sh <= avail) return (t, s);
      }
    }
    return (13, 10);
  }

  @override
  Widget build(BuildContext context) {
    final fixed = widget.collapse;
    if (fixed != null) return _body(context, fixed.clamp(0.0, 1.0).toDouble());
    return AnimatedBuilder(animation: _k, builder: (context, _) => _body(context, _k.value));
  }

  Widget _body(BuildContext context, double t) {
    final top = MediaQuery.of(context).padding.top;
    final fullH = top + kScreenHeaderH;
    final minH = top + kHeaderMinH;
    final h = fullH + (minH - fullH) * t;
    final look = _look(widget.kind);
    final w = MediaQuery.of(context).size.width;
    final isRoad = widget.kind == HeaderKind.bus || widget.kind == HeaderKind.train || widget.kind == HeaderKind.rides || widget.kind == HeaderKind.homeServices;
    final textW = widget.kind == HeaderKind.homeServices ? w * 0.5 : (isRoad ? w * 0.56 : w * 0.54);
    final bottom = isRoad ? 32.0 : 16.0;
    // back button occupies the top 56px; the text block lives strictly below it
    final avail = kScreenHeaderH - 58 - bottom;
    final sub = widget.subtitle ?? '';
    final key = '${widget.title}|$sub|$textW|$avail';
    if (key != _fitKey) {
      _fitVal = _fit(widget.title, sub, textW, avail);
      _fitKey = key;
    }
    final (titleSize, subSize) = _fitVal;
    final isTa = RegExp(r'[\u0B80-\u0BFF]').hasMatch(widget.title);
    final full = t < 0.45;
    final compact = t > 0.5;
    return SizedBox(
      width: double.infinity,
      height: h,
      child: ClipRect(
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [look.top, look.bottom])),
              ),
            ),
            if (t < 0.7)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: fullH,
                child: Opacity(
                  opacity: (1 - t * 1.5).clamp(0.0, 1.0).toDouble(),
                  child: RepaintBoundary(child: CustomPaint(painter: _ArtPainter(widget.kind, _c, top))),
                ),
              ),
            if (full)
              Positioned(
                left: 20,
                bottom: bottom,
                width: textW,
                child: Opacity(
                  opacity: (1 - t * 2.2).clamp(0.0, 1.0).toDouble(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(titleSize, weight: FontWeight.w700, color: look.title, height: 1.3)),
                      if (sub.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(subSize, color: look.sub, height: 1.3)),
                      ],
                    ],
                  ),
                ),
              ),
            if (t > 0)
              Positioned(left: 0, right: 0, bottom: 0, height: 1, child: ColoredBox(color: look.title.withAlpha((45 * t).round()))),
            // back button, (small title), buttons: one row, so the small title never reaches the buttons
            Positioned(
              left: 16,
              right: 16,
              top: top + 10 - 2 * t,
              height: 44,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (widget.showBack) HeaderButton(icon: Icons.arrow_back_rounded, onTap: () => Navigator.maybePop(context)),
                  Expanded(
                    child: compact
                        ? Align(
                            alignment: Alignment.centerLeft,
                            child: Padding(
                              padding: EdgeInsets.only(left: widget.showBack ? 12 : 4, right: 8),
                              child: Opacity(
                                opacity: ((t - 0.5) * 2).clamp(0.0, 1.0).toDouble(),
                                child: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(isTa ? 15 : 17, weight: FontWeight.w700, color: look.title)),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  for (var i = 0; i < widget.trailing.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    widget.trailing[i],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lets a [ScreenHeader] know that the list below it was scrolled (see [HeaderColumn]).
class HeaderScope extends InheritedNotifier<ValueNotifier<bool>> {
  const HeaderScope({super.key, required ValueNotifier<bool> notifier, required super.child}) : super(notifier: notifier);

  static ValueNotifier<bool>? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<HeaderScope>()?.notifier;
}

/// Use instead of `Column(children: [ScreenHeader(...), ..., Expanded(list)])`: the header stays on top (never scrolls away),
/// shrinks into a small bar when the list is scrolled down and opens again when the list is back at the top.
class HeaderColumn extends StatefulWidget {
  final List<Widget> children;
  final CrossAxisAlignment crossAxisAlignment;
  final MainAxisSize mainAxisSize;

  const HeaderColumn({super.key, required this.children, this.crossAxisAlignment = CrossAxisAlignment.center, this.mainAxisSize = MainAxisSize.max});

  @override
  State<HeaderColumn> createState() => _HeaderColumnState();
}

class _HeaderColumnState extends State<HeaderColumn> {
  final ValueNotifier<bool> _small = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _small.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical || n.depth != 0) return false;
    final px = n.metrics.pixels;
    if (n is ScrollUpdateNotification && n.dragDetails != null) {
      final d = n.scrollDelta ?? 0;
      // collapse only when the list is long enough, so the bigger list area can never pull it back to the top by itself
      if (!_small.value && d > 0 && px > 24 && n.metrics.maxScrollExtent > 140) {
        _small.value = true;
      } else if (_small.value && d < 0 && px <= 8) {
        _small.value = false;
      }
    } else if (n is ScrollEndNotification) {
      if (_small.value && px <= 8) _small.value = false;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: HeaderScope(
        notifier: _small,
        child: Column(crossAxisAlignment: widget.crossAxisAlignment, mainAxisSize: widget.mainAxisSize, children: widget.children),
      ),
    );
  }
}

/// Use instead of `ListView(children: [ScreenHeader(...), ...])`: the header is pinned at the top and shrinks while the page scrolls.
class HeaderList extends StatelessWidget {
  final ScreenHeader header;
  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final ScrollPhysics? physics;
  final ScrollController? controller;

  const HeaderList({super.key, required this.header, required this.children, this.padding = EdgeInsets.zero, this.physics, this.controller});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return CustomScrollView(
      controller: controller,
      physics: physics,
      slivers: [
        SliverPersistentHeader(pinned: true, delegate: _HeaderDelegate(header, top + kScreenHeaderH, top + kHeaderMinH)),
        SliverPadding(padding: padding, sliver: SliverList(delegate: SliverChildListDelegate(children))),
      ],
    );
  }
}

class _HeaderDelegate extends SliverPersistentHeaderDelegate {
  final ScreenHeader header;
  final double max;
  final double min;

  _HeaderDelegate(this.header, this.max, this.min);

  @override
  double get maxExtent => max;

  @override
  double get minExtent => min;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final t = (shrinkOffset / (max - min)).clamp(0.0, 1.0).toDouble();
    return header.withCollapse(t);
  }

  @override
  bool shouldRebuild(covariant _HeaderDelegate oldDelegate) => true;
}

class _ArtPainter extends CustomPainter {
  final HeaderKind kind;
  final Animation<double> anim;
  final double top;

  _ArtPainter(this.kind, this.anim, this.top) : super(repaint: anim);

  @override
  void paint(Canvas canvas, Size size) {
    final t = anim.value; // 0..1 over 24 seconds, every motion below uses a whole number of cycles
    switch (kind) {
      case HeaderKind.bus:
        _bus(canvas, size, t);
        break;
      case HeaderKind.train:
        _train(canvas, size, t);
        break;
      case HeaderKind.rides:
        _rides(canvas, size, t);
        break;
      case HeaderKind.homeServices:
        _homeServices(canvas, size, t);
        break;
      case HeaderKind.news:
        _ground(canvas, size);
        _news(canvas, size, t);
        break;
      case HeaderKind.jobs:
        _ground(canvas, size);
        _jobs(canvas, size, t);
        break;
      case HeaderKind.inbox:
        _ground(canvas, size);
        _inbox(canvas, size, t);
        break;
      case HeaderKind.report:
        _ground(canvas, size);
        _report(canvas, size, t);
        break;
      case HeaderKind.services:
        _ground(canvas, size);
        _services(canvas, size, t);
        break;
      case HeaderKind.favorites:
        _ground(canvas, size);
        _favorites(canvas, size, t);
        break;
      case HeaderKind.settings:
        _ground(canvas, size);
        _settings(canvas, size, t);
        break;
      case HeaderKind.myReports:
        _ground(canvas, size);
        _myReports(canvas, size, t);
        break;
      case HeaderKind.wallet:
        _ground(canvas, size);
        _wallet(canvas, size, t);
        break;
      case HeaderKind.assistant:
        _ground(canvas, size);
        _assistant(canvas, size, t);
        break;
    }
  }

  // ---------------------------------------------------------------- AI assistant (robot, chat bubbles, stars)
  void _assistant(Canvas canvas, Size s, double t) {
    final w = s.width;
    final h = s.height;
    const two = 2 * math.pi;

    // twinkling stars
    void star(double x, double y, double r, int k, double ph) {
      final a = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(two * k * t + ph));
      final p = Paint()..color = Colors.white.withAlpha((235 * a).round());
      final path = Path()
        ..moveTo(x, y - r)
        ..lineTo(x + r * 0.3, y - r * 0.3)
        ..lineTo(x + r, y)
        ..lineTo(x + r * 0.3, y + r * 0.3)
        ..lineTo(x, y + r)
        ..lineTo(x - r * 0.3, y + r * 0.3)
        ..lineTo(x - r, y)
        ..lineTo(x - r * 0.3, y - r * 0.3)
        ..close();
      canvas.drawPath(path, p);
    }

    star(w * 0.58, top + 66, 5, 8, 0);
    star(w * 0.70, h - 40, 4, 6, 1.7);
    star(w * 0.90, h - 34, 3.5, 12, 3.1);
    star(w * 0.52, h - 46, 3, 9, 4.4);

    // drifting chat bubbles (rise and fade)
    void bubble(double x, double phase, double sc, Color c) {
      final f = ((t * 6 + phase) % 1 + 1) % 1; // 6 cycles in 24 s
      final y = h - 30 - f * (h - top - 90);
      final a = f < 0.15 ? f / 0.15 : (f > 0.7 ? (1 - f) / 0.3 : 1.0);
      final p = Paint()..color = c.withAlpha((170 * a).round());
      canvas.drawRRect(_rr(x, y, 30 * sc, 18 * sc, 8 * sc), p);
      canvas.drawPath(
          Path()
            ..moveTo(x + 6 * sc, y + 16 * sc)
            ..lineTo(x + 4 * sc, y + 24 * sc)
            ..lineTo(x + 14 * sc, y + 17 * sc)
            ..close(),
          p);
      final d = Paint()..color = Colors.white.withAlpha((230 * a).round());
      for (var i = 0; i < 3; i++) {
        canvas.drawCircle(Offset(x + (9 + i * 6) * sc, y + 9 * sc), 1.6 * sc, d);
      }
    }

    bubble(w * 0.60, 0.0, 0.9, const Color(0xFF9334E6));
    bubble(w * 0.80, 0.45, 0.75, const Color(0xFFB57BEE));

    // robot
    final cx = w - 62;
    final bob = math.sin(two * 6 * t) * 3;
    final cy = h - 66 + bob;
    // shadow on the ground
    canvas.drawOval(Rect.fromCenter(center: Offset(cx, h - 16), width: 46 - bob * 2, height: 6), Paint()..color = Colors.black.withAlpha(22));
    // the robot is drawn smaller so it stays clear of the buttons at the top right
    canvas.save();
    canvas.translate(cx, h - 22);
    canvas.scale(0.78, 0.78);
    canvas.translate(-cx, -(cy + 23));
    // antenna
    final glow = 0.5 + 0.5 * math.sin(two * 12 * t);
    canvas.drawLine(Offset(cx, cy - 27), Offset(cx, cy - 38), Paint()..color = const Color(0xFF7B2FC9)..strokeWidth = 3..strokeCap = StrokeCap.round);
    canvas.drawCircle(Offset(cx, cy - 40), 5 + glow * 1.2, Paint()..color = const Color(0xFFE040FB).withAlpha((120 + 135 * glow).round()));
    // ears
    final ear = Paint()..color = const Color(0xFF7B2FC9);
    canvas.drawRRect(_rr(cx - 36, cy - 6, 8, 18, 4), ear);
    canvas.drawRRect(_rr(cx + 28, cy - 6, 8, 18, 4), ear);
    // head
    canvas.drawRRect(_rr(cx - 29, cy - 27, 58, 50, 16), Paint()..color = const Color(0xFF9334E6));
    canvas.drawRRect(_rr(cx - 29, cy - 27, 58, 50, 16), Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = Colors.white.withAlpha(150));
    // face plate
    canvas.drawRRect(_rr(cx - 23, cy - 20, 46, 33, 11), Paint()..color = const Color(0xFFF3E8FD));
    // eyes (blink once every 2 seconds)
    final ph = (t * 12) % 1;
    final blink = ph > 0.93 ? (1 - (ph - 0.93) / 0.07 * 0.0) * 0.15 : 1.0;
    final eyeH = 9 * blink;
    final eye = Paint()..color = const Color(0xFF4A148C);
    canvas.drawRRect(_rr(cx - 15, cy - 9 + (9 - eyeH) / 2, 9, eyeH, 4), eye);
    canvas.drawRRect(_rr(cx + 6, cy - 9 + (9 - eyeH) / 2, 9, eyeH, 4), eye);
    // smile
    final smile = Path()
      ..moveTo(cx - 8, cy + 4)
      ..quadraticBezierTo(cx, cy + 10, cx + 8, cy + 4);
    canvas.drawPath(smile, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.2..strokeCap = StrokeCap.round..color = const Color(0xFF4A148C));
    // cheeks
    canvas.drawCircle(Offset(cx - 18, cy + 5), 3, Paint()..color = const Color(0xFFE1BEE7));
    canvas.drawCircle(Offset(cx + 18, cy + 5), 3, Paint()..color = const Color(0xFFE1BEE7));
    canvas.restore();
  }

  void _ground(Canvas canvas, Size s) {
    canvas.drawRect(Rect.fromLTWH(0, s.height - 24, s.width, 24), Paint()..color = Colors.black.withAlpha(14));
  }

  RRect _rr(double x, double y, double w, double h, double r) => RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));

  // ---------------------------------------------------------------- bus + road (full width, moving)
  void _bus(Canvas canvas, Size s, double t) {
    final w = s.width;
    final h = s.height;
    const roadH = 26.0;
    final base = h - roadH;

    // clouds drift left
    void cloud(double x0, double y, double sc) {
      final span = w + 120;
      final x = ((x0 - t * span) % span + span) % span - 60;
      final p = Paint()..color = Colors.white.withAlpha(200);
      canvas.drawRRect(_rr(x, y + 8 * sc, 44 * sc, 12 * sc, 6 * sc), p);
      canvas.drawCircle(Offset(x + 14 * sc, y + 8 * sc), 9 * sc, p);
      canvas.drawCircle(Offset(x + 26 * sc, y + 4 * sc), 11 * sc, p);
      canvas.drawCircle(Offset(x + 36 * sc, y + 9 * sc), 7 * sc, p);
    }

    cloud(w * 0.15, top + 58, 0.9);
    cloud(w * 0.62, top + 30, 0.7);

    // far city (slow)
    const far = [28.0, 44.0, 34.0, 56.0, 38.0];
    final farP = Paint()..color = const Color(0xFFC3D7F5);
    final off1 = -(t * 260) % 130;
    for (var x = off1 - 130; x < w + 130; x += 130) {
      for (var i = 0; i < far.length; i++) {
        canvas.drawRect(Rect.fromLTWH(x + i * 26.0, base - far[i], 22, far[i]), farP);
      }
    }
    // near bushes (faster)
    final off2 = -(t * 520) % 130;
    final bush = Paint()..color = const Color(0xFFA8D5A2);
    for (var x = off2 - 130; x < w + 130; x += 130) {
      canvas.drawCircle(Offset(x + 20, base - 3), 8, bush);
      canvas.drawCircle(Offset(x + 32, base - 6), 6, bush);
      canvas.drawCircle(Offset(x + 84, base - 3), 9, bush);
      canvas.drawCircle(Offset(x + 98, base - 5), 6, bush);
    }

    // road + moving dashes
    canvas.drawRect(Rect.fromLTWH(0, base, w, roadH), Paint()..color = const Color(0xFF5C6B84));
    final dash = Paint()..color = Colors.white.withAlpha(220);
    final off3 = -(t * 680) % 34;
    for (var x = off3 - 34; x < w + 34; x += 34) {
      canvas.drawRRect(_rr(x, base + roadH * 0.55, 18, 3, 1.5), dash);
    }

    // bus
    const bw = 150.0;
    const bh = 58.0;
    final bx = w - bw - 14;
    final bob = math.sin(t * 2 * math.pi * 24) * 0.9;
    final by = base + 10 - bh + bob;
    canvas.drawOval(Rect.fromLTWH(bx + 6, base + 7, bw - 10, 8), Paint()..color = Colors.black.withAlpha(46));
    final body = _rr(bx, by, bw, bh, 12);
    canvas.drawRRect(body, Paint()..color = Colors.white);
    canvas.save();
    canvas.clipRRect(body);
    canvas.drawRect(Rect.fromLTWH(bx, by, bw, 5), Paint()..color = const Color(0xFF1A73E8));
    canvas.drawRect(Rect.fromLTWH(bx, by + bh * 0.62, bw, 11), Paint()..color = const Color(0xFFFBBC04));
    canvas.restore();
    final glass = Paint()..color = const Color(0xFF8DB8F4);
    for (var k = 0; k < 4; k++) {
      canvas.drawRRect(_rr(bx + 10 + k * 25, by + 12, 21, 18, 3), glass);
    }
    canvas.drawRRect(_rr(bx + bw - 36, by + 12, 27, 22, 4), Paint()..color = const Color(0xFF5F9BEF));
    canvas.drawCircle(Offset(bx + bw - 6, by + 40), 3, Paint()..color = const Color(0xFFFFE082));
    final ang = t * 2 * math.pi * 20;
    for (final wx in [bx + 32, bx + bw - 34]) {
      final c = Offset(wx, by + bh - 1);
      canvas.drawCircle(c, 11, Paint()..color = const Color(0xFF202124));
      canvas.drawCircle(c, 6.5, Paint()..color = Colors.white);
      final sp = Paint()
        ..color = const Color(0xFF202124)
        ..strokeWidth = 1.6;
      for (var i = 0; i < 4; i++) {
        final a = ang + i * math.pi / 2;
        canvas.drawLine(c, c + Offset(math.cos(a), math.sin(a)) * 6, sp);
      }
    }
  }



  // ---------------------------------------------------------------- auto-rickshaw + road (full width, moving)
  void _rides(Canvas canvas, Size s, double t) {
    final w = s.width;
    final h = s.height;
    const roadH = 26.0;
    final base = h - roadH;

    void cloud(double x0, double y, double sc) {
      final span = w + 120;
      final x = ((x0 - t * span) % span + span) % span - 60;
      final p = Paint()..color = Colors.white.withAlpha(200);
      canvas.drawRRect(_rr(x, y + 8 * sc, 44 * sc, 12 * sc, 6 * sc), p);
      canvas.drawCircle(Offset(x + 14 * sc, y + 8 * sc), 9 * sc, p);
      canvas.drawCircle(Offset(x + 26 * sc, y + 4 * sc), 11 * sc, p);
      canvas.drawCircle(Offset(x + 36 * sc, y + 9 * sc), 7 * sc, p);
    }

    cloud(w * 0.15, top + 58, 0.9);
    cloud(w * 0.62, top + 30, 0.7);
    const far = [28.0, 44.0, 34.0, 56.0, 38.0];
    final farP = Paint()..color = const Color(0xFFB8E4EB);
    final off1 = -(t * 260) % 130;
    for (var x = off1 - 130; x < w + 130; x += 130) {
      for (var i = 0; i < far.length; i++) {
        canvas.drawRect(Rect.fromLTWH(x + i * 26.0, base - far[i], 22, far[i]), farP);
      }
    }
    final off2 = -(t * 520) % 130;
    final bush = Paint()..color = const Color(0xFFA8D5A2);
    for (var x = off2 - 130; x < w + 130; x += 130) {
      canvas.drawCircle(Offset(x + 20, base - 3), 8, bush);
      canvas.drawCircle(Offset(x + 32, base - 6), 6, bush);
      canvas.drawCircle(Offset(x + 84, base - 3), 9, bush);
      canvas.drawCircle(Offset(x + 98, base - 5), 6, bush);
    }
    canvas.drawRect(Rect.fromLTWH(0, base, w, roadH), Paint()..color = const Color(0xFF5C6B84));
    final dash = Paint()..color = Colors.white.withAlpha(220);
    final off3 = -(t * 680) % 34;
    for (var x = off3 - 34; x < w + 34; x += 34) {
      canvas.drawRRect(_rr(x, base + roadH * 0.55, 18, 3, 1.5), dash);
    }

    // auto-rickshaw, facing right
    const aw = 92.0;
    const ah = 50.0;
    final ax = w - aw - 16;
    final bob = math.sin(t * 2 * math.pi * 24) * 0.9;
    final ay = base + 8 - ah + bob;
    canvas.drawOval(Rect.fromLTWH(ax + 2, base + 5, aw - 4, 8), Paint()..color = Colors.black.withAlpha(46));
    const green = Color(0xFF1B5E20);
    const yellow = Color(0xFFFBBC04);
    // roof
    canvas.drawRRect(_rr(ax, ay, 64, 9, 4.5), Paint()..color = green);
    // cabin: yellow lower body with a window band above it
    canvas.drawRRect(_rr(ax + 3, ay + 9, 58, 14, 2), Paint()..color = const Color(0xFFCFE6FF));
    canvas.drawRect(Rect.fromLTWH(ax + 3, ay + 9, 3, 14), Paint()..color = green);
    canvas.drawRect(Rect.fromLTWH(ax + 58, ay + 9, 3, 14), Paint()..color = green);
    canvas.drawRRect(_rr(ax, ay + 23, 66, 20, 4), Paint()..color = yellow);
    canvas.drawRect(Rect.fromLTWH(ax, ay + 32, 66, 3), Paint()..color = green);
    // front: windscreen slope + nose
    final nose = Path()
      ..moveTo(ax + 64, ay + 2)
      ..lineTo(ax + 74, ay + 23)
      ..lineTo(ax + aw - 2, ay + 30)
      ..quadraticBezierTo(ax + aw + 1, ay + 34, ax + aw - 1, ay + 42)
      ..lineTo(ax + 60, ay + 43)
      ..lineTo(ax + 60, ay + 23)
      ..close();
    canvas.drawPath(nose, Paint()..color = yellow);
    final wsh = Path()
      ..moveTo(ax + 62, ay + 9)
      ..lineTo(ax + 64, ay + 4)
      ..lineTo(ax + 72, ay + 22)
      ..lineTo(ax + 62, ay + 22)
      ..close();
    canvas.drawPath(wsh, Paint()..color = const Color(0xFF8DB8F4));
    canvas.drawCircle(Offset(ax + aw - 4, ay + 34), 2.6, Paint()..color = const Color(0xFFFFF3B0));
    // wheels: two at the back, one at the front (plain tyres with a turning hub mark)
    final ang = t * 2 * math.pi * 20;
    for (final wx in [ax + 14, ax + 36, ax + aw - 16]) {
      final c = Offset(wx, ay + ah - 5);
      canvas.drawCircle(c, 8.5, Paint()..color = const Color(0xFF202124));
      canvas.drawCircle(c, 4.2, Paint()..color = const Color(0xFFDDE3EC));
      canvas.drawCircle(c + Offset(math.cos(ang), math.sin(ang)) * 2.4, 1.1, Paint()..color = const Color(0xFF202124));
    }
  }

  // ---------------------------------------------------------------- house + gear + wrench (home services)
  void _homeServices(Canvas canvas, Size s, double t) {
    final w = s.width;
    final h = s.height;
    const groundH = 26.0;
    final base = h - groundH;

    void cloud(double x0, double y, double sc) {
      final span = w + 120;
      final x = ((x0 - t * span) % span + span) % span - 60;
      final p = Paint()..color = Colors.white.withAlpha(200);
      canvas.drawRRect(_rr(x, y + 8 * sc, 44 * sc, 12 * sc, 6 * sc), p);
      canvas.drawCircle(Offset(x + 14 * sc, y + 8 * sc), 9 * sc, p);
      canvas.drawCircle(Offset(x + 26 * sc, y + 4 * sc), 11 * sc, p);
      canvas.drawCircle(Offset(x + 36 * sc, y + 9 * sc), 7 * sc, p);
    }

    cloud(w * 0.15, top + 58, 0.9);
    cloud(w * 0.62, top + 30, 0.7);

    // far houses (slow), like the far city of the bus screen
    const far = [24.0, 36.0, 28.0, 44.0, 30.0];
    final farP = Paint()..color = const Color(0xFFF6D9B9);
    final off1 = -(t * 260) % 130;
    for (var x = off1 - 130; x < w + 130; x += 130) {
      for (var i = 0; i < far.length; i++) {
        canvas.drawRect(Rect.fromLTWH(x + i * 26.0, base - far[i], 22, far[i]), farP);
      }
    }

    // pavement strip
    canvas.drawRect(Rect.fromLTWH(0, base, w, groundH), Paint()..color = const Color(0xFFE6D3BD));
    canvas.drawRect(Rect.fromLTWH(0, base, w, 3), Paint()..color = const Color(0xFFA8D5A2));

    // house (right side, under the language button)
    const hw = 92.0;
    const hh = 38.0;
    final hx = w - hw - 14;
    final hy = base - hh + 2;
    canvas.drawRRect(_rr(hx, hy, hw, hh, 3), Paint()..color = Colors.white);
    final roof = Path()
      ..moveTo(hx - 8, hy + 2)
      ..lineTo(hx + hw / 2, hy - 22)
      ..lineTo(hx + hw + 8, hy + 2)
      ..close();
    canvas.drawPath(roof, Paint()..color = const Color(0xFFE37400));
    canvas.drawRRect(_rr(hx + hw / 2 - 9, hy + 14, 18, hh - 14, 3), Paint()..color = const Color(0xFFFBBC04));
    canvas.drawRRect(_rr(hx + 10, hy + 11, 18, 16, 3), Paint()..color = const Color(0xFF8DB8F4));
    canvas.drawRRect(_rr(hx + hw - 28, hy + 11, 18, 16, 3), Paint()..color = const Color(0xFF8DB8F4));

    // turning gear on the pavement, left of the house (stays right of the text block)
    final gc = Offset(hx - 17, base - 14);
    final ga = t * 2 * math.pi * 12;
    final gp = Paint()..color = const Color(0xFF5C6B84);
    for (var i = 0; i < 8; i++) {
      canvas.save();
      canvas.translate(gc.dx, gc.dy);
      canvas.rotate(ga + i * math.pi / 4);
      canvas.drawRRect(_rr(-3, -15, 6, 7, 1.5), gp);
      canvas.restore();
    }
    canvas.drawCircle(gc, 10.5, gp);
    canvas.drawCircle(gc, 4.5, Paint()..color = const Color(0xFFEBF3FF));
  }

  // ---------------------------------------------------------------- train + track (full width, moving)
  void _train(Canvas canvas, Size s, double t) {
    final w = s.width;
    final h = s.height;
    const trackH = 26.0;
    final base = h - trackH;

    void cloud(double x0, double y, double sc) {
      final span = w + 120;
      final x = ((x0 - t * span) % span + span) % span - 60;
      final p = Paint()..color = Colors.white.withAlpha(200);
      canvas.drawRRect(_rr(x, y + 8 * sc, 44 * sc, 12 * sc, 6 * sc), p);
      canvas.drawCircle(Offset(x + 14 * sc, y + 8 * sc), 9 * sc, p);
      canvas.drawCircle(Offset(x + 26 * sc, y + 4 * sc), 11 * sc, p);
      canvas.drawCircle(Offset(x + 36 * sc, y + 9 * sc), 7 * sc, p);
    }

    cloud(w * 0.15, top + 58, 0.9);
    cloud(w * 0.62, top + 30, 0.7);

    // far city (slow)
    const far = [28.0, 44.0, 34.0, 56.0, 38.0];
    final farP = Paint()..color = const Color(0xFFD3D8F1);
    final off1 = -(t * 260) % 130;
    for (var x = off1 - 130; x < w + 130; x += 130) {
      for (var i = 0; i < far.length; i++) {
        canvas.drawRect(Rect.fromLTWH(x + i * 26.0, base - far[i], 22, far[i]), farP);
      }
    }
    // near bushes (faster)
    final off2 = -(t * 520) % 130;
    final bush = Paint()..color = Colors.green.shade200;
    for (var x = off2 - 130; x < w + 130; x += 130) {
      canvas.drawCircle(Offset(x + 20, base - 3), 8, bush);
      canvas.drawCircle(Offset(x + 32, base - 6), 6, bush);
      canvas.drawCircle(Offset(x + 84, base - 3), 9, bush);
      canvas.drawCircle(Offset(x + 98, base - 5), 6, bush);
    }

    // track bed, sleepers (moving) and two rails
    canvas.drawRect(Rect.fromLTWH(0, base, w, trackH), Paint()..color = const Color(0xFF5C6B84));
    final sleeper = Paint()..color = const Color(0xFF3F4B61);
    final off3 = -(t * 680) % 24;
    for (var x = off3 - 24; x < w + 24; x += 24) {
      canvas.drawRRect(_rr(x, base + 3, 9, trackH - 6, 2), sleeper);
    }
    final rail = Paint()..color = Colors.white.withAlpha(230);
    canvas.drawRect(Rect.fromLTWH(0, base + 7, w, 2.4), rail);
    canvas.drawRect(Rect.fromLTWH(0, base + trackH - 11, w, 2.4), rail);

    // engine + coach, on the rails
    const eW = 66.0;
    const cW = 70.0;
    const gap = 4.0;
    const th = 52.0;
    const total = eW + gap + cW;
    final x0 = w - total - 14;
    final bob = math.sin(t * 2 * math.pi * 24) * 0.8;
    final y0 = base + 12 - th + bob;
    canvas.drawOval(Rect.fromLTWH(x0 + 6, base + 7, total - 10, 8), Paint()..color = Colors.black.withAlpha(46));

    // coach (behind, left)
    final coach = _rr(x0, y0, cW, th, 9);
    canvas.drawRRect(coach, Paint()..color = Colors.white);
    canvas.save();
    canvas.clipRRect(coach);
    canvas.drawRect(Rect.fromLTWH(x0, y0, cW, 5), Paint()..color = const Color(0xFF7986CB));
    canvas.drawRect(Rect.fromLTWH(x0, y0 + th * 0.62, cW, 9), Paint()..color = const Color(0xFFFBBC04));
    canvas.restore();
    final glass = Paint()..color = const Color(0xFF8DB8F4);
    for (var k = 0; k < 3; k++) {
      canvas.drawRRect(_rr(x0 + 7 + k * 21, y0 + 11, 16, 16, 3), glass);
    }

    // engine (front, right) with a sloped nose
    final ex = x0 + cW + gap;
    final nose = Path()
      ..moveTo(ex, y0)
      ..lineTo(ex + eW - 20, y0)
      ..quadraticBezierTo(ex + eW - 2, y0 + 6, ex + eW, y0 + 26)
      ..lineTo(ex + eW, y0 + th - 8)
      ..quadraticBezierTo(ex + eW, y0 + th, ex + eW - 8, y0 + th)
      ..lineTo(ex, y0 + th)
      ..close();
    canvas.drawPath(nose, Paint()..color = Colors.white);
    canvas.save();
    canvas.clipPath(nose);
    canvas.drawRect(Rect.fromLTWH(ex, y0, eW, 5), Paint()..color = const Color(0xFF7986CB));
    canvas.drawRect(Rect.fromLTWH(ex, y0 + th * 0.62, eW, 9), Paint()..color = const Color(0xFFFBBC04));
    canvas.restore();
    final cab = Path()
      ..moveTo(ex + 8, y0 + 11)
      ..lineTo(ex + eW - 24, y0 + 11)
      ..quadraticBezierTo(ex + eW - 12, y0 + 13, ex + eW - 8, y0 + 26)
      ..lineTo(ex + 8, y0 + 26)
      ..close();
    canvas.drawPath(cab, Paint()..color = const Color(0xFF5F9BEF));
    canvas.drawCircle(Offset(ex + eW - 5, y0 + 38), 3, Paint()..color = const Color(0xFFFFE082));
    // coupling
    canvas.drawRect(Rect.fromLTWH(x0 + cW - 1, y0 + th - 14, gap + 2, 4), Paint()..color = const Color(0xFF202124));

    // wheels
    final ang = t * 2 * math.pi * 20;
    for (final wx in [x0 + 15, x0 + cW - 15, ex + 13, ex + eW - 18]) {
      final c = Offset(wx, y0 + th - 1);
      canvas.drawCircle(c, 8, Paint()..color = const Color(0xFF202124));
      canvas.drawCircle(c, 4.6, Paint()..color = Colors.white);
      final sp = Paint()
        ..color = const Color(0xFF202124)
        ..strokeWidth = 1.4;
      for (var i = 0; i < 4; i++) {
        final a = ang + i * math.pi / 2;
        canvas.drawLine(c, c + Offset(math.cos(a), math.sin(a)) * 4.6, sp);
      }
    }
  }

  // ---------------------------------------------------------------- newspaper
  void _news(Canvas canvas, Size s, double t) {
    final ox = s.width - 196;
    final oy = s.height - 148;
    final bob = math.sin(t * 2 * math.pi * 12) * 3;
    canvas.save();
    canvas.translate(ox, oy);

    // back green sheet (tilted)
    canvas.save();
    canvas.translate(124, 80 - bob * 0.6);
    canvas.rotate(0.16 + math.sin(t * 2 * math.pi * 8) * 0.02);
    canvas.drawRRect(_rr(-42, -42, 84, 84, 8), Paint()..color = const Color(0xFF93CDA2));
    canvas.restore();

    // front paper
    canvas.save();
    canvas.translate(0, bob);
    canvas.drawRRect(_rr(32, 30, 116, 96, 9), Paint()..color = Colors.black.withAlpha(18));
    canvas.drawRRect(_rr(30, 26, 116, 96, 9), Paint()..color = Colors.white);
    canvas.drawRRect(_rr(42, 38, 56, 12, 3), Paint()..color = const Color(0xFF1E7D3A));
    canvas.drawRRect(_rr(42, 58, 38, 30, 4), Paint()..color = const Color(0xFFCDE8D4));
    final line = Paint()..color = const Color(0xFFD3D6DB);
    for (var i = 0; i < 3; i++) {
      canvas.drawRRect(_rr(88, 58 + i * 10, 46, 5, 2.5), line);
    }
    canvas.drawRRect(_rr(42, 98, 92, 5, 2.5), line);
    canvas.drawRRect(_rr(42, 108, 66, 5, 2.5), line);
    canvas.restore();

    // live red dot with ripple
    final ph = (t * 24) % 1;
    const dot = Offset(158, 50);
    canvas.drawCircle(dot, 8 + 12 * ph, Paint()
      ..color = const Color(0xFFE53935).withAlpha((120 * (1 - ph)).round())
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
    canvas.drawCircle(dot, 7, Paint()..color = const Color(0xFFE53935));
    canvas.restore();
  }

  // ---------------------------------------------------------------- briefcase
  void _jobs(Canvas canvas, Size s, double t) {
    final ox = s.width - 196;
    final oy = s.height - 148;
    final bob = math.sin(t * 2 * math.pi * 12) * 3;
    final bob2 = math.sin(t * 2 * math.pi * 12 + 2.2) * 3;
    canvas.save();
    canvas.translate(ox, oy);

    // paper behind
    canvas.save();
    canvas.translate(94, 44 + bob2 * 0.6);
    canvas.rotate(-0.14);
    canvas.drawRRect(_rr(-36, -26, 72, 52, 6), Paint()..color = Colors.white);
    final line = Paint()..color = const Color(0xFFD7DAF0);
    canvas.drawRRect(_rr(-26, -14, 40, 5, 2.5), line);
    canvas.drawRRect(_rr(-26, -4, 52, 5, 2.5), line);
    canvas.restore();

    // briefcase
    canvas.save();
    canvas.translate(0, bob);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(86, 42, 44, 24), const Radius.circular(8)), Paint()
      ..color = const Color(0xFF2A3590)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7);
    canvas.drawRRect(_rr(54, 60, 108, 70, 11), Paint()..color = const Color(0xFF3F4FB0));
    canvas.drawRect(const Rect.fromLTWH(54, 88, 108, 9), Paint()..color = const Color(0xFF2A3590));
    canvas.drawRRect(_rr(101, 85, 14, 16, 3), Paint()..color = const Color(0xFFFBBC04));
    canvas.restore();

    // ID card
    canvas.save();
    canvas.translate(0, bob2);
    canvas.drawRRect(_rr(6, 82, 66, 40, 6), Paint()..color = Colors.white);
    canvas.drawCircle(const Offset(22, 97), 7, Paint()..color = const Color(0xFFB7BCE8));
    final gl = Paint()..color = const Color(0xFFD3D6DB);
    canvas.drawRRect(_rr(34, 90, 30, 4, 2), gl);
    canvas.drawRRect(_rr(34, 98, 22, 4, 2), gl);
    canvas.drawRRect(_rr(12, 110, 50, 4, 2), gl);
    canvas.restore();

    // location pin (bounces)
    final jump = -(math.sin(t * 2 * math.pi * 12).abs()) * 7;
    canvas.save();
    canvas.translate(172, 46 + jump);
    final pin = Path()
      ..moveTo(0, 26)
      ..cubicTo(-14, 10, -12, -2, 0, -2)
      ..cubicTo(12, -2, 14, 10, 0, 26)
      ..close();
    final pinPath = Path()
      ..addOval(Rect.fromCircle(center: const Offset(0, 8), radius: 11))
      ..addPath(pin, Offset.zero);
    canvas.drawPath(pinPath, Paint()..color = const Color(0xFFE53935));
    canvas.drawCircle(const Offset(0, 8), 4, Paint()..color = Colors.white);
    canvas.restore();

    canvas.restore();
  }

  // ---------------------------------------------------------------- bell (notifications)
  void _inbox(Canvas canvas, Size s, double t) {
    final ox = s.width - 196;
    final oy = s.height - 148;
    canvas.save();
    canvas.translate(ox + 96, oy + 22);
    final swing = math.sin(t * 2 * math.pi * 12) * 0.16;
    canvas.save();
    canvas.rotate(swing);
    canvas.translate(0, 40);
    final body = Path()
      ..moveTo(-34, 38)
      ..cubicTo(-34, 22, -28, -32, 0, -32)
      ..cubicTo(28, -32, 34, 22, 34, 38)
      ..close();
    canvas.drawCircle(const Offset(0, -38), 5, Paint()..color = const Color(0xFFE09A0B));
    canvas.drawPath(body, Paint()..color = const Color(0xFFFBBC04));
    canvas.drawRRect(_rr(-40, 34, 80, 11, 5.5), Paint()..color = const Color(0xFFE09A0B));
    canvas.drawCircle(Offset(math.sin(t * 2 * math.pi * 12 + 1.2) * 4, 52), 7, Paint()..color = const Color(0xFF8A5A0A));
    canvas.drawRRect(_rr(-18, -14, 8, 30, 4), Paint()..color = Colors.white.withAlpha(110));
    canvas.restore();
    // sound arcs
    for (var i = 0; i < 2; i++) {
      final ph = ((t * 12) + i * 0.5) % 1;
      final p = Paint()
        ..color = const Color(0xFFE09A0B).withAlpha((150 * (1 - ph)).round())
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      final r = 52 + 16 * ph;
      canvas.drawArc(Rect.fromCircle(center: const Offset(0, 60), radius: r), -math.pi * 0.2 - 0.5, 0.5, false, p);
      canvas.drawArc(Rect.fromCircle(center: const Offset(0, 60), radius: r), -math.pi * 0.8, 0.5, false, p);
    }
    // red badge with ripple
    final ph = (t * 24) % 1;
    const dot = Offset(40, 22);
    canvas.drawCircle(dot, 8 + 12 * ph, Paint()
      ..color = const Color(0xFFE53935).withAlpha((120 * (1 - ph)).round())
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
    canvas.drawCircle(dot, 8, Paint()..color = const Color(0xFFE53935));
    canvas.restore();
  }

  // ---------------------------------------------------------------- warning sign (report an issue)
  void _report(Canvas canvas, Size s, double t) {
    final ox = s.width - 196;
    final oy = s.height - 148;
    final bob = math.sin(t * 2 * math.pi * 12) * 3;
    canvas.save();
    canvas.translate(ox, oy);
    // paper behind
    canvas.save();
    canvas.translate(52, 78 + bob * 0.5);
    canvas.rotate(-0.12);
    canvas.drawRRect(_rr(-40, -48, 80, 96, 8), Paint()..color = Colors.white);
    final line = Paint()..color = const Color(0xFFF2D2C8);
    for (var i = 0; i < 4; i++) {
      canvas.drawRRect(_rr(-28, -34 + i * 14, i.isEven ? 56 : 40, 5, 2.5), line);
    }
    canvas.restore();
    // triangle
    final pulse = 1 + math.sin(t * 2 * math.pi * 24) * 0.04;
    canvas.save();
    canvas.translate(116, 76 + bob);
    canvas.scale(pulse);
    final tri = Path()
      ..moveTo(0, -40)
      ..lineTo(44, 34)
      ..lineTo(-44, 34)
      ..close();
    canvas.drawPath(tri, Paint()
      ..color = const Color(0xFFE8710A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeJoin = StrokeJoin.round);
    canvas.drawPath(tri, Paint()..color = const Color(0xFFE8710A));
    canvas.drawRRect(_rr(-4, -12, 8, 28, 4), Paint()..color = Colors.white);
    canvas.drawCircle(const Offset(0, 24), 4.5, Paint()..color = Colors.white);
    canvas.restore();
    // red dot with ripple
    final ph = (t * 24) % 1;
    const dot = Offset(172, 40);
    canvas.drawCircle(dot, 7 + 12 * ph, Paint()
      ..color = const Color(0xFFE53935).withAlpha((120 * (1 - ph)).round())
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
    canvas.drawCircle(dot, 6, Paint()..color = const Color(0xFFE53935));
    canvas.restore();
  }

  // ---------------------------------------------------------------- service tiles (all services, misc)
  void _services(Canvas canvas, Size s, double t) {
    final ox = s.width - 196;
    final oy = s.height - 148;
    canvas.save();
    canvas.translate(ox + 44, oy + 24);
    const cols = [Color(0xFF1A73E8), Color(0xFF34A853), Color(0xFFFBBC04), Color(0xFFEA4335)];
    for (var i = 0; i < 4; i++) {
      final x = (i % 2) * 58.0;
      final y = (i ~/ 2) * 58.0;
      final bob = math.sin(t * 2 * math.pi * 12 + i * 1.3) * 4;
      canvas.drawRRect(_rr(x + 2, y + 4 + bob, 50, 50, 14), Paint()..color = Colors.black.withAlpha(16));
      canvas.drawRRect(_rr(x, y + bob, 50, 50, 14), Paint()..color = cols[i]);
      canvas.drawCircle(Offset(x + 25, y + 25 + bob), 10, Paint()..color = Colors.white.withAlpha(230));
    }
    canvas.restore();
  }

  Path _heart(double sc) => Path()
    ..moveTo(0, 0.9 * sc)
    ..cubicTo(-1.1 * sc, 0.1 * sc, -1.0 * sc, -0.9 * sc, 0, -0.4 * sc)
    ..cubicTo(1.0 * sc, -0.9 * sc, 1.1 * sc, 0.1 * sc, 0, 0.9 * sc)
    ..close();

  // ---------------------------------------------------------------- beating heart (favourites)
  void _favorites(Canvas canvas, Size s, double t) {
    final ox = s.width - 196;
    final oy = s.height - 148;
    final bob = math.sin(t * 2 * math.pi * 12) * 3;
    canvas.save();
    canvas.translate(ox, oy);
    // saved ticket behind
    canvas.save();
    canvas.translate(56, 82 + bob * 0.5);
    canvas.rotate(-0.12);
    canvas.drawRRect(_rr(-38, -46, 76, 92, 8), Paint()..color = Colors.white);
    canvas.drawRRect(_rr(-26, -32, 36, 26, 5), Paint()..color = const Color(0xFFBBD2F5));
    final line = Paint()..color = const Color(0xFFF4C6D6);
    for (var i = 0; i < 3; i++) {
      canvas.drawRRect(_rr(-26, 4 + i * 12, i == 2 ? 34 : 52, 5, 2.5), line);
    }
    canvas.restore();
    // big heart (beats)
    final beat = 1 + math.max(0.0, math.sin(t * 2 * math.pi * 24)) * 0.08;
    canvas.save();
    canvas.translate(126, 76 + bob);
    canvas.scale(beat);
    canvas.drawPath(_heart(46).shift(const Offset(2, 5)), Paint()..color = Colors.black.withAlpha(20));
    canvas.drawPath(
      _heart(46),
      Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFF8A80), Color(0xFFE53935)]).createShader(const Rect.fromLTWH(-46, -42, 92, 84)),
    );
    canvas.drawCircle(const Offset(-16, -14), 5, Paint()..color = Colors.white.withAlpha(110));
    canvas.restore();
    // little hearts floating up
    for (var i = 0; i < 3; i++) {
      final ph = ((t * 12) + i / 3) % 1;
      canvas.save();
      canvas.translate(150 + (i - 1) * 16 + math.sin(ph * 6) * 4, 46 - ph * 38);
      canvas.drawPath(_heart(6 + i * 2.0), Paint()..color = const Color(0xFFE53935).withAlpha((200 * (1 - ph)).round()));
      canvas.restore();
    }
    canvas.restore();
  }

  // ---------------------------------------------------------------- profile + gear (me / settings)
  void _settings(Canvas canvas, Size s, double t) {
    final ox = s.width - 196;
    final oy = s.height - 148;
    final bob = math.sin(t * 2 * math.pi * 12) * 3;
    canvas.save();
    canvas.translate(ox, oy);
    // avatar
    canvas.save();
    canvas.translate(94, 76 + bob);
    final disc = Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 46));
    canvas.drawCircle(const Offset(2, 5), 46, Paint()..color = Colors.black.withAlpha(20));
    canvas.drawPath(disc, Paint()..color = const Color(0xFF26A69A));
    canvas.save();
    canvas.clipPath(disc);
    canvas.drawCircle(const Offset(0, -10), 15, Paint()..color = Colors.white);
    canvas.drawOval(const Rect.fromLTWH(-28, 10, 56, 50), Paint()..color = Colors.white);
    canvas.restore();
    canvas.restore();
    // turning gear
    canvas.save();
    canvas.translate(162, 44 - bob * 0.5);
    canvas.rotate(t * 2 * math.pi * 3);
    final gp = Paint()..color = const Color(0xFF0B7A75);
    for (var i = 0; i < 8; i++) {
      canvas.save();
      canvas.rotate(i * math.pi / 4);
      canvas.drawRRect(_rr(-4.5, -22, 9, 12, 2), gp);
      canvas.restore();
    }
    canvas.drawCircle(Offset.zero, 17, gp);
    canvas.drawCircle(Offset.zero, 7, Paint()..color = const Color(0xFFE3F4F2));
    canvas.restore();
    // toggle switch (slides)
    final k = (math.sin(t * 2 * math.pi * 6) + 1) / 2;
    canvas.drawRRect(_rr(140, 100, 46, 24, 12), Paint()..color = Color.lerp(const Color(0xFFB0BEC5), const Color(0xFF26A69A), k)!);
    canvas.drawCircle(Offset(152 + 22 * k, 112), 9, Paint()..color = Colors.white);
    canvas.restore();
  }

  // ---------------------------------------------------------------- money pouch with coins dropping in (my wallet)
  void _wallet(Canvas canvas, Size s, double t) {
    final ox = s.width - 196;
    final oy = s.height - 148;
    final bob = math.sin(t * 2 * math.pi * 8) * 2.5;
    // coins fall into the pouch, one after another (each one every 3 seconds)
    canvas.save();
    canvas.translate(ox, oy);
    var squash = 0.0;
    for (var i = 0; i < 3; i++) {
      final ph = (t * 8 + i / 3) % 1;
      final cx = 78.0 + i * 24;
      if (ph < 0.55) {
        final k = ph / 0.55;
        final y = -4 + 66 * k * k; // speeds up as it falls
        final a = k > 0.8 ? ((1 - k) / 0.2) : 1.0;
        final r = 12 - 3 * k;
        canvas.drawCircle(Offset(cx, y), r, Paint()..color = const Color(0xFFFFC83D).withAlpha((255 * a).round()));
        canvas.drawCircle(Offset(cx, y), r - 3, Paint()
          ..color = const Color(0xFFE5A100).withAlpha((255 * a).round())
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6);
        canvas.drawCircle(Offset(cx - 3, y - 3), 2, Paint()..color = Colors.white.withAlpha((150 * a).round()));
        if (k > 0.9) squash = math.max(squash, (k - 0.9) / 0.1);
      } else if (ph < 0.7) {
        squash = math.max(squash, 1 - (ph - 0.55) / 0.15);
      }
    }
    // pouch body
    final sc = 1 + squash * 0.045;
    canvas.save();
    canvas.translate(110, 132 + bob);
    canvas.scale(1 / sc, sc);
    canvas.translate(-110, -132);
    canvas.drawRRect(_rr(46, 62, 128, 70, 16).shift(const Offset(2, 5)), Paint()..color = Colors.black.withAlpha(22));
    final body = _rr(44, 58, 128, 70, 16);
    canvas.drawRRect(body, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1D8C78), Color(0xFF176355), Color(0xFF1D63DC)]).createShader(const Rect.fromLTWH(44, 58, 128, 70)));
    // stitched seam and flap
    canvas.drawRRect(_rr(44, 58, 128, 22, 12), Paint()..color = Colors.white.withAlpha(30));
    final dash = Paint()
      ..color = Colors.white.withAlpha(110)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (var x = 54.0; x < 160; x += 9) {
      canvas.drawLine(Offset(x, 84), Offset(x + 4, 84), dash);
    }
    // clasp
    canvas.drawRRect(_rr(142, 96, 40, 28, 9), Paint()..color = const Color(0xFF0F4A40));
    canvas.drawCircle(const Offset(158, 110), 6.5, Paint()..color = const Color(0xFFFFC83D));
    canvas.drawCircle(const Offset(158, 110), 2.5, Paint()..color = const Color(0xFF0F4A40));
    // slot where coins go in
    canvas.drawRRect(_rr(64, 52, 76, 9, 4.5), Paint()..color = const Color(0xFF0F4A40));
    canvas.restore();
    // sparkles when a coin lands
    for (var i = 0; i < 3; i++) {
      final ph = (t * 8 + i / 3) % 1;
      if (ph >= 0.55 && ph < 0.85) {
        final k = (ph - 0.55) / 0.3;
        final c = Offset(78.0 + i * 24, 50 - 12 * k);
        final a = (200 * (1 - k)).round();
        final sp = Paint()
          ..color = Colors.white.withAlpha(a)
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(c.translate(-5, 0), c.translate(5, 0), sp);
        canvas.drawLine(c.translate(0, -5), c.translate(0, 5), sp);
      }
    }
    canvas.restore();
  }

  // ---------------------------------------------------------------- clipboard with ticks (my reports)
  void _myReports(Canvas canvas, Size s, double t) {
    final ox = s.width - 196;
    final oy = s.height - 148;
    final bob = math.sin(t * 2 * math.pi * 12) * 3;
    canvas.save();
    canvas.translate(ox, oy + bob);
    canvas.drawRRect(_rr(54, 24, 100, 108, 10), Paint()..color = Colors.black.withAlpha(18));
    canvas.drawRRect(_rr(52, 20, 100, 108, 10), Paint()..color = Colors.white);
    canvas.drawRRect(_rr(86, 12, 32, 16, 6), Paint()..color = const Color(0xFF5E35B1));
    final n = (((t * 12) % 1) * 4).floor(); // 0..3 ticks shown, then starts again
    for (var i = 0; i < 3; i++) {
      final y = 52.0 + i * 28;
      final on = i < n;
      canvas.drawCircle(Offset(72, y), 9, Paint()..color = on ? const Color(0xFF43A047) : const Color(0xFFE3DAF8));
      if (on) {
        final p = Path()
          ..moveTo(67.5, y)
          ..lineTo(71, y + 3.5)
          ..lineTo(77, y - 3.5);
        canvas.drawPath(p, Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
      }
      canvas.drawRRect(_rr(90, y - 6, i == 1 ? 44 : 52, 6, 3), Paint()..color = const Color(0xFFD7CDEE));
      canvas.drawRRect(_rr(90, y + 3, 34, 4, 2), Paint()..color = const Color(0xFFEAE4F8));
    }
    // red dot with ripple
    final ph = (t * 24) % 1;
    const dot = Offset(160, 30);
    canvas.drawCircle(dot, 7 + 11 * ph, Paint()
      ..color = const Color(0xFFE53935).withAlpha((110 * (1 - ph)).round())
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
    canvas.drawCircle(dot, 6, Paint()..color = const Color(0xFFE53935));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ArtPainter old) => old.kind != kind || old.top != top;
}

/// Use as `appBar:` of a Scaffold to get the common header on a screen: `appBar: ScreenAppBar(kind: HeaderKind.news, title: ...)`.
class ScreenAppBar extends StatelessWidget implements PreferredSizeWidget {
  final HeaderKind kind;
  final String title;
  final String? subtitle;
  final List<Widget> trailing;

  const ScreenAppBar({super.key, required this.kind, required this.title, this.subtitle, this.trailing = const []});

  @override
  Size get preferredSize {
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    return Size.fromHeight(kScreenHeaderH + view.padding.top / view.devicePixelRatio);
  }

  @override
  Widget build(BuildContext context) => ScreenHeader(kind: kind, title: title, subtitle: subtitle, trailing: trailing);
}

/// Small white pill button (icon + text) for the header, e.g. "Mark all read".
class HeaderPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const HeaderPill({super.key, required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [BoxShadow(color: Colors.black.withAlpha(24), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: kBrand),
            const SizedBox(width: 6),
            Text(label, style: ts(12.5, weight: FontWeight.w700, color: kBrand)),
          ],
        ),
      ),
    );
  }
}
