import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../new_header.dart' show kNxBg, kNxNavy, kNxSoft, kNxBorder;

/// Home Services: small helpers shared by the screen and the booking sheet.
String hs(dynamic v) => (v ?? '').toString();
double hsNum(dynamic v) => v is num ? v.toDouble() : (double.tryParse('${v ?? ''}') ?? 0);
List<Map<String, dynamic>> hsRows(dynamic v) => [for (final x in (v as List<dynamic>? ?? const <dynamic>[])) if (x is Map) Map<String, dynamic>.from(x)];

/// English or Tamil text of a row (falls back to English when the Tamil one is empty).
String hsT(Map<String, dynamic> m, String en, String ta) {
  final t = hs(m[ta]);
  return app.lang == 'ta' && t.isNotEmpty ? t : hs(m[en]);
}

const Color kHsBg = Color(0xFFF7FAFD); // same soft page colour as Bus Timings

/// Solid page colour (a see-through one lets the black window show) + a text scale that cannot get huge.
/// Kept so old callers still work. Text size now comes from the app-wide text size setting, like Bus Timings.
Widget hsScale(BuildContext context, Widget child) => child;

IconData hsIcon(String key) {
  switch (key) {
    case 'bolt':
      return Icons.bolt_rounded;
    case 'plumb':
      return Icons.plumbing_rounded;
    case 'snow':
      return Icons.ac_unit_rounded;
    case 'hammer':
      return Icons.handyman_rounded;
    case 'broom':
      return Icons.cleaning_services_rounded;
    case 'drop':
      return Icons.water_drop_rounded;
    case 'paint':
      return Icons.format_paint_rounded;
    case 'bug':
      return Icons.pest_control_rounded;
    case 'tv':
      return Icons.tv_rounded;
    default:
      return Icons.build_rounded;
  }
}

class HsTone {
  final Color bg;
  final Color fg;
  final Color line;
  const HsTone(this.bg, this.fg, this.line);
}

HsTone hsTone(String key) => const HsTone(kNxSoft, kNxNavy, kNxBorder);

/// Avatar colours for a technician (same technician = same colour).
List<Color> hsAvatar(int id) {
  const sets = <List<Color>>[
    [Color(0xFF2B7BAE), Color(0xFF1B4F80)],
    [Color(0xFF1D5282), Color(0xFF17375E)],
    [Color(0xFF2B7BAE), Color(0xFF1D5282)],
    [Color(0xFF3A86B8), Color(0xFF1B4F80)],
  ];
  return sets[id.abs() % sets.length];
}

const List<String> kHsSlotIds = ['morning', 'afternoon', 'evening'];

IconData hsSlotIcon(String id) => id == 'morning' ? Icons.wb_sunny_rounded : (id == 'afternoon' ? Icons.wb_cloudy_rounded : Icons.nightlight_round);

String hsSlotName(String id) {
  if (id == 'morning') return app.tr('Morning', 'காலை');
  if (id == 'afternoon') return app.tr('Afternoon', 'மதியம்');
  return app.tr('Evening', 'மாலை');
}

/// "9 AM - 12 PM" from the admin settings.
String hsSlotTime(Map<String, dynamic> settings, String id) {
  final key = id == 'morning' ? 'Hs.SlotMorning' : (id == 'afternoon' ? 'Hs.SlotAfternoon' : 'Hs.SlotEvening');
  final v = hs(settings[key]);
  if (v.isNotEmpty) return v;
  return id == 'morning' ? '9 AM - 12 PM' : (id == 'afternoon' ? '12 PM - 4 PM' : '4 PM - 8 PM');
}

/// Tracker step of a request: 0 Requested, 1 Callback Done, 2 Technician On Way, 3 finished.
int hsStep(String status) {
  switch (status) {
    case 'CallbackDone':
      return 1;
    case 'OnTheWay':
      return 2;
    case 'Completed':
      return 3;
    default:
      return 0;
  }
}

Future<void> hsCall(String phone) async {
  final p = phone.replaceAll(RegExp(r'\s+'), '');
  if (p.isEmpty) return;
  await launchUrl(Uri.parse('tel:$p'));
}

void hsMsg(BuildContext context, String text) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 3)));
}
