import 'package:flutter/material.dart';

import 'app_state.dart';
import 'theme.dart';

const Color _kMint = Color(0xFFE8F4F1);
const Color _kExitBlue = Color(0xFF1D63DC);

/// "Leaving I ❤️ APK?" bottom sheet shown when the person presses back on the Home screen.
/// Returns 'exit' (leave the app) or null (stay).
Future<String?> showExitSheet(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x590F172A),
    isScrollControlled: true,
    builder: (_) => const _ExitSheet(),
  );
}

class _ExitSheet extends StatelessWidget {
  const _ExitSheet();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
            boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 24, offset: Offset(0, -4))],
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: const Color(0xFFE2E8F0), borderRadius: BorderRadius.circular(4)))),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(color: _kMint, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x1A176355))),
                      child: const Icon(Icons.favorite_rounded, color: Color(0xFFDC2626), size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(app.tr('Leaving I ❤️ APK?', 'I ❤️ APK-ஐ விட்டு செல்கிறீர்களா?'), style: ts(17, weight: FontWeight.w800, color: const Color(0xFF0F172A))),
                          const SizedBox(height: 4),
                          Text(
                            app.tr('Bus timings, town news and local jobs, all in one app. Come back soon!', 'பேருந்து நேரங்கள், ஊர் செய்திகள், உள்ளூர் வேலைகள் எல்லாமே ஒரே ஆப்-இல். விரைவில் மீண்டும் வாருங்கள்!'),
                            style: ts(13, weight: FontWeight.w500, color: const Color(0xFF475569), height: 1.45),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(child: _btn(app.tr('Stay', 'இருக்கிறேன்'), primary: false, onTap: () => Navigator.pop(context))),
                    const SizedBox(width: 10),
                    Expanded(child: _btn(app.tr('Exit App', 'வெளியேறு'), primary: true, onTap: () => Navigator.pop(context, 'exit'))),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _btn(String label, {required bool primary, required VoidCallback onTap}) {
    return SizedBox(
      height: 48,
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          backgroundColor: primary ? _kExitBlue : const Color(0xFFF1F5F9),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        child: Text(label, maxLines: 1, style: ts(13.5, weight: primary ? FontWeight.w800 : FontWeight.w700, color: primary ? Colors.white : const Color(0xFF1E293B))),
      ),
    );
  }
}
