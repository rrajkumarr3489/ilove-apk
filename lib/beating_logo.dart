import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The "I ♥ APK" logo with the heart beating (lub-dub) all the time.
/// [size] is the width/height of the (square) logo picture.
class BeatingLogo extends StatefulWidget {
  final double size;
  final String asset;
  final bool animate;

  const BeatingLogo({super.key, this.size = 48, this.asset = 'assets/logo.png', this.animate = true});

  @override
  State<BeatingLogo> createState() => _BeatingLogoState();
}

class _BeatingLogoState extends State<BeatingLogo> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));
    if (widget.animate) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        children: [
          Image.asset(widget.asset, width: widget.size, height: widget.size, fit: BoxFit.contain),
          if (widget.animate)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (context, _) => CustomPaint(painter: _HeartPainter(_c.value)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HeartPainter extends CustomPainter {
  final double t;

  _HeartPainter(this.t);

  // where the red heart sits inside the 1024 x 1024 logo picture
  static const double _x = 482 / 1024, _y = 252 / 1024, _w = 324 / 1024, _h = 304 / 1024;

  static double _bump(double x) => (x <= 0 || x >= 1) ? 0 : math.sin(x * math.pi);

  /// two quick beats, then a rest
  static double pulse(double t) => math.max(_bump(t / 0.22), _bump((t - 0.28) / 0.22) * 0.75);

  @override
  void paint(Canvas canvas, Size size) {
    final p = pulse(t);
    if (p <= 0.01) return;
    final cx = (_x + _w / 2) * size.width;
    final cy = (_y + _h * 0.55) * size.height;
    final w = _w * size.width, h = _h * size.height;
    final scale = 1 + 0.30 * p;
    final path = Path()
      ..moveTo(.5, .18)
      ..cubicTo(.5, .0, .88, -.14, 1, .30)
      ..cubicTo(1, .60, .72, .84, .5, 1)
      ..cubicTo(.28, .84, 0, .60, 0, .30)
      ..cubicTo(.12, -.14, .5, .0, .5, .18)
      ..close();
    final m = Matrix4.identity()
      ..translate(cx, cy)
      ..scale(scale, scale)
      ..translate(-w / 2, -h * 0.55)
      ..scale(w, h);
    final shaped = path.transform(m.storage);
    // soft glow, then the heart itself
    canvas.drawPath(shaped, Paint()..color = const Color(0xFFEA4335).withAlpha((90 * p).round())..maskFilter = MaskFilter.blur(BlurStyle.normal, size.width * 0.03));
    canvas.drawPath(shaped, Paint()..color = const Color(0xFFEA4335));
  }

  @override
  bool shouldRepaint(_HeartPainter old) => old.t != t;
}
