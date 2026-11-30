import 'package:flutter/material.dart';

import '../app_state.dart';
import '../bus/bus_api.dart';

/// Small helpers shared by the Dine-Out screens.
double dn(dynamic v) => v is num ? v.toDouble() : (double.tryParse('${v ?? ''}') ?? 0);
String ds(dynamic v) => (v ?? '').toString();
List<Map<String, dynamic>> drows(dynamic v) => [for (final x in (v as List<dynamic>? ?? const <dynamic>[])) if (x is Map) Map<String, dynamic>.from(x)];

String dineName(Map<String, dynamic> h, {String key = 'name'}) {
  final ta = ds(h['${key}Ta']);
  return app.lang == 'ta' && ta.isNotEmpty ? ta : ds(h['${key}En']);
}

String dineHotelName(Map<String, dynamic> h) => dineName(h, key: 'hotelName').isNotEmpty ? dineName(h, key: 'hotelName') : dineName(h);

/// 20:00 -> 8:00 PM
String dineTime(String hhmm) {
  final p = hhmm.split(':');
  if (p.length < 2) return hhmm;
  final h = int.tryParse(p[0]) ?? 0;
  final m = p[1].padLeft(2, '0').substring(0, 2);
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:$m ${h >= 12 ? 'PM' : 'AM'}';
}

/// yyyy-MM-dd (India date, no time zone) -> Today / Tomorrow / 3 Dec
String dineDay(String iso) {
  final d = DateTime.tryParse(iso.length >= 10 ? iso.substring(0, 10) : iso);
  if (d == null) return iso;
  final now = DateTime.now();
  final diff = DateTime(d.year, d.month, d.day).difference(DateTime(now.year, now.month, now.day)).inDays;
  if (diff == 0) return app.tr('Today', 'இன்று');
  if (diff == 1) return app.tr('Tomorrow', 'நாளை');
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${m[d.month - 1]}';
}

String dineIso(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

int dineGuests(String seating) {
  switch (seating) {
    case '2 Members':
      return 2;
    case '6 Members':
      return 6;
    case '8+ Group':
      return 8;
    default:
      return 4;
  }
}

String dineSeating(String s) {
  switch (s) {
    case '2 Members':
      return app.tr('2 Members', '2 பேர்');
    case '4 Members':
      return app.tr('4 Members', '4 பேர்');
    case '6 Members':
      return app.tr('6 Members', '6 பேர்');
    case '8+ Group':
      return app.tr('8+ Group', '8+ குழு');
    case 'AC Family Hall':
      return app.tr('❄️ AC Family Hall', '❄️ AC குடும்ப அரங்கு');
    default:
      return s;
  }
}

void dineMsg(BuildContext context, String m) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(behavior: SnackBarBehavior.floating, content: Text(m)));
}

String dineErr(Object e) => BusApi.friendly(e);
