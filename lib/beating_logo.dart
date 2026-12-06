import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'logo_data.dart';

final Uint8List _letters = base64Decode(kLogoLettersB64.replaceAll(RegExp(r'\s'), ''));
final Uint8List _heart = base64Decode(kLogoHeartB64.replaceAll(RegExp(r'\s'), ''));

/// The "I ♥ APK" logo. Only the heart of the logo itself blinks - softly (it fades a little and comes back), nothing else moves.
/// [size] is the width/height of the (square) logo picture.
class BeatingLogo extends StatefulWidget {
  final double size;
  final bool animate;

  const BeatingLogo({super.key, this.size = 48, this.animate = true});

  @override
  State<BeatingLogo> createState() => _BeatingLogoState();
}

class _BeatingLogoState extends State<BeatingLogo> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
    if (widget.animate) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _piece(Uint8List bytes, List<double> box) {
    final k = widget.size / kLogoCanvas;
    return Positioned(
      left: box[0] * k,
      top: box[1] * k,
      width: box[2] * k,
      height: box[3] * k,
      child: Image.memory(bytes, fit: BoxFit.fill, gaplessPlayback: true, filterQuality: FilterQuality.medium),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        children: [
          _piece(_letters, kLogoLettersBox),
          AnimatedBuilder(
            animation: _c,
            builder: (context, child) {
              // 1.0 (full red) -> 0.4 (light) -> 1.0, smooth
              final v = widget.animate ? 0.7 + 0.3 * math.cos(_c.value * 2 * math.pi) : 1.0;
              return Opacity(opacity: v, child: child);
            },
            child: Stack(children: [_piece(_heart, kLogoHeartBox)]),
          ),
        ],
      ),
    );
  }
}
