import 'package:flutter/material.dart';

import 'new_header.dart' show kNxNavy, kNxInk, kNxBorder;

/// TEST ONLY: a slider at the bottom of one screen that changes the text size of that screen live,
/// so the best size can be chosen by eye. Remove after the size is confirmed.
final ValueNotifier<double> kFontTest = ValueNotifier<double>(1.0);

class FontTestWrap extends StatelessWidget {
  final Widget child;

  const FontTestWrap({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: kFontTest,
      builder: (context, v, _) {
        final base = MediaQuery.textScalerOf(context).scale(1.0);
        return Stack(
          children: [
            MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(base * v)),
              child: child,
            ),
            Positioned(
              left: 10,
              right: 10,
              bottom: MediaQuery.of(context).padding.bottom + 8,
              child: Material(
                elevation: 8,
                borderRadius: BorderRadius.circular(18),
                color: Colors.white,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: kNxBorder)),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('TEST  Text size: ${(v * 100).round()}%', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: kNxInk)),
                      Slider(
                        value: v,
                        min: 0.4,
                        max: 1.0,
                        divisions: 12,
                        activeColor: kNxNavy,
                        onChanged: (x) => kFontTest.value = x,
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          for (final p in const [0.5, 0.6, 0.7, 0.8, 0.9, 1.0])
                            GestureDetector(
                              onTap: () => kFontTest.value = p,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                decoration: BoxDecoration(color: (v - p).abs() < 0.01 ? kNxNavy : const Color(0xFFEAF1FA), borderRadius: BorderRadius.circular(12)),
                                child: Text('${(p * 100).round()}%', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: (v - p).abs() < 0.01 ? Colors.white : kNxInk)),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
