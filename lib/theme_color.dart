import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_state.dart';
import 'bus/bus_widgets.dart';
import 'new_header.dart';
import 'theme.dart';

/// One colour the person can pick for the app: the main colour, a darker shade (selected icons) and a soft tint (selected tab background).
class BrandPalette {
  final String en;
  final String ta;
  final Color brand;
  final Color dark;
  final Color tint;
  const BrandPalette(this.en, this.ta, this.brand, this.dark, this.tint);
}

const List<BrandPalette> kPalettes = [
  BrandPalette('Blue', 'நீலம்', Color(0xFF1A73E8), Color(0xFF1557B0), Color(0xFFE8F0FE)),   // the standard colour
  BrandPalette('Orange', 'ஆரஞ்சு', Color(0xFFE8590C), Color(0xFFB8470A), Color(0xFFFDEBDD)),
  BrandPalette('Green', 'பச்சை', Color(0xFF1E8E5A), Color(0xFF146C43), Color(0xFFE3F4EB)),
  BrandPalette('Purple', 'ஊதா', Color(0xFF7B3FE4), Color(0xFF5B27B8), Color(0xFFEFE7FD)),
  BrandPalette('Pink', 'இளஞ்சிவப்பு', Color(0xFFD6336C), Color(0xFFA8204F), Color(0xFFFCE4EE)),
  BrandPalette('Teal', 'டீல்', Color(0xFF0F9D9D), Color(0xFF0B7373), Color(0xFFDFF4F4)),
  BrandPalette('Red', 'சிவப்பு', Color(0xFFD32F2F), Color(0xFFA52222), Color(0xFFFDE7E7)),
  BrandPalette('Indigo', 'அடர் நீலம்', Color(0xFF3F51B5), Color(0xFF2C3A8C), Color(0xFFE5E8F8)),
];

/// The colour the person picked in Settings. Saved on the phone; the standard blue is used until they choose.
class ThemeColorState extends ChangeNotifier {
  int index = 0;

  BrandPalette get palette => kPalettes[index];

  Future<void> init() async {
    try {
      final p = await SharedPreferences.getInstance();
      final i = p.getInt('themeColor') ?? 0;
      index = (i < 0 || i >= kPalettes.length) ? 0 : i;
    } catch (_) {
      index = 0;
    }
  }

  Future<void> set(int i) async {
    if (i < 0 || i >= kPalettes.length || i == index) return;
    index = i;
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt('themeColor', i);
    } catch (_) {}
  }
}

final ThemeColorState themeColor = ThemeColorState();

/// Use these (not const) where an accent should follow the chosen colour.
Color get brandNow => themeColor.palette.brand;
Color get brandDarkNow => themeColor.palette.dark;
Color get tintNow => themeColor.palette.tint;

/// Settings row: a set of colour dots; tapping one changes the accent colour of the whole app.
class ThemeColorRow extends StatelessWidget {
  const ThemeColorRow({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: themeColor,
      builder: (context, _) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: kNxSoft, borderRadius: BorderRadius.circular(15)),
                    child: const Icon(Icons.palette_outlined, color: kNxNavy, size: 23),
                  ),
                  const SizedBox(width: 14),
                  Expanded(child: Text(app.tr('Theme colour', 'தீம் நிறம்'), style: ts(16, weight: FontWeight.w800, color: kNxInk))),
                  Text(app.tr(themeColor.palette.en, themeColor.palette.ta), style: ts(13, color: kNxMuted)),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (var i = 0; i < kPalettes.length; i++)
                    GestureDetector(
                      onTap: () => themeColor.set(i),
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: kPalettes[i].brand,
                          shape: BoxShape.circle,
                          border: Border.all(color: i == themeColor.index ? kNxInk : Colors.transparent, width: 2.5),
                        ),
                        child: i == themeColor.index ? const Icon(Icons.check_rounded, color: Colors.white, size: 22) : null,
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
