import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'brand_data.dart';

final Uint8List _wideLetters = base64Decode(kWideLettersB64.replaceAll(RegExp(r'\s'), ''));
final Uint8List _wideHeart = base64Decode(kWideHeartB64.replaceAll(RegExp(r'\s'), ''));
final Uint8List _iconBase = base64Decode(kIconBaseB64.replaceAll(RegExp(r'\s'), ''));
final Uint8List _iconHeart = base64Decode(kIconHeartB64.replaceAll(RegExp(r'\s'), ''));

/// The heart's movement - a soft, cute "lub-dub" heartbeat: two small pulses, then a calm pause. No flashing / fading.
class _HeartBeat extends StatefulWidget {
  final Widget child;
  final bool animate;

  const _HeartBeat({required this.child, this.animate = true});

  @override
  State<_HeartBeat> createState() => _HeartBeatState();
}

class _HeartBeatState extends State<_HeartBeat> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700));
    if (widget.animate) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static double _seg(double t, double a, double b, double from, double to) {
    final x = ((t - a) / (b - a)).clamp(0.0, 1.0);
    return from + (to - from) * Curves.easeInOut.transform(x);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.animate) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = _c.value;
        double scale = 1;
        if (t < 0.14) {
          scale = _seg(t, 0, 0.14, 1, 1.09); // lub
        } else if (t < 0.28) {
          scale = _seg(t, 0.14, 0.28, 1.09, 1);
        } else if (t < 0.40) {
          scale = _seg(t, 0.28, 0.40, 1, 1.05); // dub
        } else if (t < 0.54) {
          scale = _seg(t, 0.40, 0.54, 1.05, 1);
        }
        return Transform.scale(scale: scale, child: child);
      },
      child: widget.child,
    );
  }
}

/// The wide "I ♥ APK  ARUPPUKOTTAI" logo. Only its heart blinks. [height] is the height of the whole logo.
class BrandLogo extends StatelessWidget {
  final double height;
  final bool animate;

  const BrandLogo({super.key, this.height = 44, this.animate = true});

  @override
  Widget build(BuildContext context) {
    final k = height / kWideH;
    return SizedBox(
      width: kWideW * k,
      height: height,
      child: Stack(
        children: [
          Positioned.fill(child: Image.memory(_wideLetters, fit: BoxFit.fill, gaplessPlayback: true, filterQuality: FilterQuality.medium)),
          Positioned(
            left: kWideHeart[0] * k,
            top: kWideHeart[1] * k,
            width: kWideHeart[2] * k,
            height: kWideHeart[3] * k,
            child: _HeartBeat(
              animate: animate,
              child: Image.memory(_wideHeart, fit: BoxFit.fill, gaplessPlayback: true, filterQuality: FilterQuality.medium),
            ),
          ),
        ],
      ),
    );
  }
}

/// The blue square app icon (white "I ♥ APK") with rounded corners, for the opening screen. Only its heart blinks.
class BrandIcon extends StatelessWidget {
  final double size;

  const BrandIcon({super.key, this.size = 200});

  @override
  Widget build(BuildContext context) {
    final k = size / kIconW;
    final radius = BorderRadius.circular(size * 0.23);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [BoxShadow(color: const Color(0xFF1A73E8).withAlpha(80), blurRadius: size * 0.12, offset: Offset(0, size * 0.05))],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            Positioned.fill(child: Image.memory(_iconBase, fit: BoxFit.fill, gaplessPlayback: true, filterQuality: FilterQuality.medium)),
            Positioned(
              left: kIconHeart[0] * k,
              top: kIconHeart[1] * k,
              width: kIconHeart[2] * k,
              height: kIconHeart[3] * k,
              child: _HeartBeat(
                child: Image.memory(_iconHeart, fit: BoxFit.fill, gaplessPlayback: true, filterQuality: FilterQuality.medium),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
