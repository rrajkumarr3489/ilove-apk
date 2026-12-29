import 'package:flutter/material.dart' show TextStyle, FontWeight, Color;
import 'package:flutter/foundation.dart';

import '../app_state.dart';
import '../bus/bus_api.dart';
import '../new_header.dart' show kNxInk;
import '../theme.dart';

/// Train Timings: the stations + settings are downloaded once and shared by every Train screen.

/// Tamil letters look bigger than English ones, so (exactly like the Bus screens) they get a size 2 smaller.
double tz(double v) => app.lang == 'ta' ? v - 2 : v;

/// Same as ts() but with the Tamil size reduction.
TextStyle tts(double size, {FontWeight weight = FontWeight.w500, Color color = kNxInk, double? height}) => ts(tz(size), weight: weight, color: color, height: height);

String tS(dynamic v) => (v ?? '').toString();
List<Map<String, dynamic>> tRows(dynamic v) => [for (final x in (v as List<dynamic>? ?? const <dynamic>[])) if (x is Map) Map<String, dynamic>.from(x)];
int? tInt(dynamic v) => v is num ? v.toInt() : int.tryParse(tS(v));

/// English or Tamil text of a row (falls back to English when the Tamil one is empty).
String tT(Map<String, dynamic> m, String en, String ta) {
  final t = tS(m[ta]);
  return app.lang == 'ta' && t.isNotEmpty ? t : tS(m[en]);
}

DateTime tDayOnly(DateTime d) => DateTime(d.year, d.month, d.day);
bool tSameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

List<String> get tDayShort => app.lang == 'ta' ? ['தி', 'செ', 'பு', 'வி', 'வெ', 'ச', 'ஞா'] : ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
List<String> get tDayLong => app.lang == 'ta' ? ['திங்கள்', 'செவ்வாய்', 'புதன்', 'வியாழன்', 'வெள்ளி', 'சனி', 'ஞாயிறு'] : ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const List<String> kMonths = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "10 Dec" style
String tFmtDate(DateTime d) => '${d.day} ${kMonths[d.month - 1]}';

/// "5h 20m" from minutes
String tDur(int? m) {
  if (m == null || m < 0) return '';
  final h = m ~/ 60;
  final r = m % 60;
  if (h == 0) return '${r}m';
  return r == 0 ? '${h}h' : '${h}h ${r}m';
}

/// Does the train run on the day the passenger is looking at? [dayNo] = the day number of the stop on the train's own timeline (1 = start day).
bool tRunsOn(String runDays, DateTime date, int dayNo) {
  if (runDays.length != 7) return true;
  final origin = tDayOnly(date).subtract(Duration(days: (dayNo < 1 ? 1 : dayNo) - 1));
  return runDays[origin.weekday - 1] == '1';
}

class TrainRepo extends ChangeNotifier {
  List<Map<String, dynamic>> stations = [];
  Map<String, dynamic> settings = {};
  bool loading = false;
  String? error;
  DateTime? lastLoad;

  bool get hasData => stations.isNotEmpty;

  Future<void> load({bool force = false}) async {
    if (loading) return;
    if (!force && hasData && lastLoad != null && DateTime.now().difference(lastLoad!).inMinutes < 5) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final r = await BusApi.get('/train/home') as Map<String, dynamic>;
      stations = tRows(r['stations']);
      settings = r['settings'] is Map ? Map<String, dynamic>.from(r['settings'] as Map) : <String, dynamic>{};
      lastLoad = DateTime.now();
    } catch (e) {
      error = BusApi.friendly(e);
    }
    loading = false;
    notifyListeners();
  }

  Map<String, dynamic>? station(int? id) {
    if (id == null) return null;
    for (final s in stations) {
      if (tInt(s['stationId']) == id) return s;
    }
    return null;
  }

  String name(int? id) {
    final s = station(id);
    return s == null ? '' : tT(s, 'nameEn', 'nameTa');
  }

  String code(int? id) {
    final s = station(id);
    return s == null ? '' : tS(s['code']);
  }

  int? get homeId {
    final c = tS(settings['Trains.HomeStation']).toUpperCase();
    for (final s in stations) {
      if (tS(s['code']).toUpperCase() == c) return tInt(s['stationId']);
    }
    return null;
  }

  String get homeName => name(homeId);

  /// Newly added station (by a user) is shown at once without waiting for a re-download.
  void addStationLocal(Map<String, dynamic> s) {
    final id = tInt(s['stationId']);
    if (id == null || station(id) != null) return;
    stations = [...stations, {...s, 'trainCount': 0}];
    notifyListeners();
  }

  bool get enabled => tS(settings['Trains.Enabled']) != '0';
  bool get allowSubmit => tS(settings['Trains.AllowSubmit']) != '0';
  String get notice => app.lang == 'ta' && tS(settings['Trains.NoticeTa']).isNotEmpty ? tS(settings['Trains.NoticeTa']) : tS(settings['Trains.NoticeEn']);
  String get liveUrl => tS(settings['Trains.LiveUrl']);
  String get updatedOn => tS(settings['Trains.UpdatedOn']);

  int get trainTotal {
    // every station counts the trains that stop there; the biggest number is a fair "trains listed" figure for the home station
    final h = station(homeId);
    return h == null ? 0 : (tInt(h['trainCount']) ?? 0);
  }

  // ---------- recent searches (kept on the phone) ----------
  List<List<int>> recents() {
    final raw = app.getString('train.recent') ?? '';
    final out = <List<int>>[];
    for (final p in raw.split('|')) {
      final a = p.split('>');
      if (a.length != 2) continue;
      final f = int.tryParse(a[0]);
      final t = int.tryParse(a[1]);
      if (f != null && t != null && station(f) != null && station(t) != null) out.add([f, t]);
    }
    return out;
  }

  void addRecent(int from, int to) {
    final list = recents().where((e) => !(e[0] == from && e[1] == to)).toList();
    list.insert(0, [from, to]);
    app.setString('train.recent', list.take(5).map((e) => '${e[0]}>${e[1]}').join('|'));
    app.setString('train.lastFrom', '$from');
    app.setString('train.lastTo', '$to');
  }
}

final TrainRepo trainRepo = TrainRepo();
