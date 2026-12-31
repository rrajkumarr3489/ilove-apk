import 'dart:math' as math;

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
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final t = controller.value * 10.0; // seconds
          // the year blinks: bright -> dim -> bright, about 1.3 times a second
          final blink = 0.5 + 0.5 * math.cos(t * 2 * math.pi * 1.3);
          final yearOpacity = 0.28 + 0.72 * Curves.easeInOut.transform(blink);
          final glow = 6.0 + 22.0 * blink;
          return CustomPaint(
            painter: _SkyPainter(t),
            child: LayoutBuilder(builder: (context, box) {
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
                    SizedBox(height: small ? 0 : 2),
                    Opacity(
                      opacity: yearOpacity,
                      child: ShaderMask(
                        blendMode: BlendMode.srcIn,
                        shaderCallback: (r) => const LinearGradient(
                          colors: [Color(0xFFFFF1B8), Color(0xFFFFC94D), Color(0xFFE8A22E)],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ).createShader(r),
                        child: Container(
                          decoration: BoxDecoration(boxShadow: [BoxShadow(color: Color.fromRGBO(255, 200, 80, 0.55 * blink), blurRadius: glow, spreadRadius: -2)]),
                          child: Text('$year', style: ts(small ? 50 : 56, weight: FontWeight.w900, color: Colors.white, height: 1.08)),
                        ),
                      ),
                    ),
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
                      decoration: BoxDecoration(
                        color: const Color(0x2EFFFFFF),
                        borderRadius: BorderRadius.circular(14),
                      ),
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
          );
        },
      ),
    );
  }
}

/// Night sky with twinkling stars, bursting fireworks and a string of blinking lights on top and bottom.
class _SkyPainter extends CustomPainter {
  final double t; // seconds 0..10

  _SkyPainter(this.t);

  static const _colors = [
    Color(0xFFFFD36E),
    Color(0xFFFF6FA5),
    Color(0xFF6FE3FF),
    Color(0xFFFFFFFF),
    Color(0xFFB69CFF),
    Color(0xFF7CFFB2),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()..shader = const LinearGradient(colors: [Color(0xFF0B2447), Color(0xFF1D5282), Color(0xFF2B6FB0)], begin: Alignment.topCenter, end: Alignment.bottomCenter).createShader(rect),
    );

    // stars
    final rs = math.Random(7);
    final sp = Paint();
    for (var i = 0; i < 46; i++) {
      final x = rs.nextDouble() * size.width, y = rs.nextDouble() * size.height * 0.8;
      final ph = rs.nextDouble() * 6.28;
      final a = 0.25 + 0.75 * (0.5 + 0.5 * math.sin(t * 3 + ph));
      sp.color = Colors.white.withOpacity(a * 0.8);
      canvas.drawCircle(Offset(x, y), 0.8 + rs.nextDouble() * 1.1, sp);
    }

    // fireworks: a new one every 1.1 s, each lives 1.9 s
    final bp = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < 9; i++) {
      final start = i * 1.1;
      final age = (t - start) / 1.9;
      if (age < 0 || age > 1) continue;
      final r = math.Random(100 + i * 13);
      final cx = size.width * (0.12 + 0.76 * r.nextDouble());
      final cy = size.height * (0.18 + 0.38 * r.nextDouble());
      final col = _colors[i % _colors.length];
      final col2 = _colors[(i + 2) % _colors.length];
      final radius = size.height * (0.42 + 0.18 * r.nextDouble());
      final e = Curves.easeOutCubic.transform(age);
      final fade = (1 - age) * (age < 0.08 ? age / 0.08 : 1);
      const n = 30;
      for (var k = 0; k < n; k++) {
        final ang = (k / n) * 6.2832 + r.nextDouble() * 0.2;
        final sp2 = 0.65 + 0.35 * r.nextDouble();
        final dx = math.cos(ang) * radius * sp2 * e;
        final dy = math.sin(ang) * radius * sp2 * e + age * age * size.height * 0.16; // falls a little
        bp.color = (k.isEven ? col : col2).withOpacity(fade.clamp(0.0, 1.0));
        bp.strokeWidth = 2.6 * (1 - age * 0.5);
        canvas.drawCircle(Offset(cx + dx, cy + dy), 1.6 * (1 - age * 0.4), bp..style = PaintingStyle.fill);
        // little tail
        final tx = math.cos(ang) * radius * sp2 * e * 0.86, ty = math.sin(ang) * radius * sp2 * e * 0.86 + age * age * size.height * 0.16;
        bp
          ..color = (k.isEven ? col : col2).withOpacity((fade * 0.45).clamp(0.0, 1.0))
          ..style = PaintingStyle.stroke;
        canvas.drawLine(Offset(cx + tx, cy + ty), Offset(cx + dx, cy + dy), bp);
      }
    }

    // string of blinking lights along the top and the bottom edge
    final lp = Paint();
    const bulbs = 22;
    for (var side = 0; side < 2; side++) {
      final y = side == 0 ? 5.0 : size.height - 5.0;
      for (var i = 0; i < bulbs; i++) {
        final x = (i + 0.5) * size.width / bulbs;
        final on = ((t * 2.2).floor() + i + side) % 3 == 0;
        final c = _colors[i % _colors.length];
        if (on) {
          lp.color = c.withOpacity(0.35);
          canvas.drawCircle(Offset(x, y), 7, lp);
        }
        lp.color = c.withOpacity(on ? 1 : 0.35);
        canvas.drawCircle(Offset(x, y), 2.6, lp);
      }
    }

    // thin gold countdown line (10 s)
    final prog = (t / 10).clamp(0.0, 1.0);
    canvas.drawRect(Rect.fromLTWH(0, size.height - 2.5, size.width * (1 - prog), 2.5), Paint()..color = const Color(0xCCFFD36E));
  }

  @override
  bool shouldRepaint(covariant _SkyPainter old) => old.t != t;
}
