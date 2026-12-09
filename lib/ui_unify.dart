import 'package:flutter/material.dart';

import 'app_state.dart';
import 'theme.dart' as th;

/// One look for Rides, Home Services (and later other screens) = the Bus Timings look.
/// Page colour is [kBusBg] (F5F8FE). Cards are white with a clear border and a soft shadow, so every box can be seen.

/// Box border: clearly visible on the soft page colour.
const Color kBox = Color(0xFFCFDBEF);

/// Soft shadow under every card.
final List<BoxShadow> kBoxShadow = [BoxShadow(color: const Color(0xFF1B3A6B).withAlpha(22), blurRadius: 12, offset: const Offset(0, 4))];

/// White card decoration, radius 16 like the Bus cards. [sel] gives it the brand colour border.
BoxDecoration uBox({Color color = Colors.white, bool sel = false, double r = 16, bool shadow = true, Color accent = th.kBrand}) => BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(r),
      border: Border.all(color: sel ? accent : kBox, width: sel ? 1.6 : 1),
      boxShadow: shadow ? kBoxShadow : const [],
    );

/// Same font rule as Bus Timings: Tamil is 2 smaller. Small sizes are lifted a little so they are easy to read.
TextStyle uts(double size, {FontWeight weight = FontWeight.w500, Color color = th.kInk, double? height}) {
  final s = size < 13 ? size + 1.5 : size;
  return th.ts(app.lang == 'ta' ? s - 2 : s, weight: weight, color: color, height: height);
}

/// Pill / chip like the Bus day buttons: brand colour + soft shadow when selected, white with a border when not.
Widget uChip(String label, bool on, VoidCallback onTap, {IconData? icon, Color accent = th.kBrand}) {
  return GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: on ? accent : Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: on ? accent : kBox),
        boxShadow: on ? [BoxShadow(color: accent.withAlpha(60), blurRadius: 8, offset: const Offset(0, 3))] : const [],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 16, color: on ? Colors.white : accent), const SizedBox(width: 6)],
        Text(label, style: uts(13, weight: FontWeight.w800, color: on ? Colors.white : th.kInk)),
      ]),
    ),
  );
}

/// Orange tones of Home Services (same as its home-screen icon colour).
const Color kSvcDark = Color(0xFFB45309);
const Color kSvcTint = Color(0xFFFFF0DD);
