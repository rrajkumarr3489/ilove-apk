import 'package:flutter/material.dart';

import 'app_state.dart';
import 'feature_flags.dart';
import 'theme.dart';

const Color _kMint = Color(0xFFE8F4F1);
const Color _kTeal = Color(0xFF176355);
const Color _kExitBlue = Color(0xFF1D63DC);

/// "Leaving I ❤️ APK?" bottom sheet shown when the person presses back on the Home screen.
/// Returns 'exit' (leave the app), 'food' (open Food & Hotels) or null (stay).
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
                      child: Icon(showFood ? Icons.restaurant_rounded : Icons.favorite_rounded, color: showFood ? _kTeal : const Color(0xFFDC2626), size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(app.tr('Leaving I ❤️ APK?', 'I ❤️ APK-ஐ விட்டு செல்கிறீர்களா?'), style: ts(17, weight: FontWeight.w800, color: const Color(0xFF0F172A))),
                          const SizedBox(height: 4),
                          if (showFood) ...[
                          Text.rich(
                            TextSpan(
                              style: ts(13, weight: FontWeight.w500, color: const Color(0xFF475569), height: 1.45),
                              children: app.lang == 'ta'
                                  ? const [
                                      TextSpan(text: 'சூடான பிரியாணி, பரோட்டா, டிபன் வேண்டுமா? போகும் முன் அருப்புக்கோட்டையின் பிடித்தமான '),
                                      TextSpan(text: 'உணவகங்களில்', style: TextStyle(fontWeight: FontWeight.w800, color: _kTeal)),
                                      TextSpan(text: ' ஆர்டர் செய்யுங்கள்!'),
                                    ]
                                  : const [
                                      TextSpan(text: "Craving hot biryani, parotta, or tiffin? Order from Aruppukottai's favorite "),
                                      TextSpan(text: 'Food & Hotels', style: TextStyle(fontWeight: FontWeight.w800, color: _kTeal)),
                                      TextSpan(text: ' before you go!'),
                                    ],
                            ),
                          ),
                          ] else
                            Text(
                              app.tr("Come back soon! Bus timings, news and local services of Aruppukottai are always here for you.", 'விரைவில் மீண்டும் வாருங்கள்! அருப்புக்கோட்டையின் பேருந்து நேரங்கள், செய்திகள், உள்ளூர் சேவைகள் எப்போதும் இங்கே உங்களுக்காக.'),
                              style: ts(13, weight: FontWeight.w500, color: const Color(0xFF475569), height: 1.45),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (showFood) ...[
                const SizedBox(height: 16),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => Navigator.pop(context, 'food'),
                    child: Ink(
                      decoration: BoxDecoration(color: _kMint, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x1A176355))),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(app.tr('Explore Food & Hotels', 'உணவகங்களைப் பாருங்கள்'), style: ts(12.5, weight: FontWeight.w700, color: _kTeal)),
                                const SizedBox(height: 1),
                                Text(app.tr('Fresh local meals, biryani & snacks delivered fast', 'புதிய உள்ளூர் உணவு, பிரியாணி, ஸ்நாக்ஸ் வேகமாக டெலிவரி'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(11, weight: FontWeight.w500, color: const Color(0xCC176355))),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(app.tr('Order →', 'ஆர்டர் →'), style: ts(12, weight: FontWeight.w800, color: _kTeal)),
                        ],
                      ),
                    ),
                  ),
                ),
                ],
                const SizedBox(height: 16),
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
