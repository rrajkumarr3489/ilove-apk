import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../bus/bus_api.dart';
import '../theme.dart';

/// Train Timings (ரயில் நேரங்கள்): trains between two stations, the Aruppukottai station board, and a search by train number / name.
/// Open to everyone. The timings are entered by the admin (Admin > Train Timings).

String _s(dynamic v) => (v ?? '').toString();
List<Map<String, dynamic>> _rows(dynamic v) => [for (final x in (v as List<dynamic>? ?? const <dynamic>[])) if (x is Map) Map<String, dynamic>.from(x)];
int? _int(dynamic v) => v is num ? v.toInt() : int.tryParse(_s(v));

/// English or Tamil text of a row (falls back to English when the Tamil one is empty).
String _t(Map<String, dynamic> m, String en, String ta) {
  final t = _s(m[ta]);
  return app.lang == 'ta' && t.isNotEmpty ? t : _s(m[en]);
}

const Color _kBg = Color(0xFFF0F9FF);
const Color _kEdge = Color(0xFFBAE6FD);

List<String> get _dayShort => app.lang == 'ta' ? ['தி', 'செ', 'பு', 'வி', 'வெ', 'ச', 'ஞா'] : ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
List<String> get _dayLong => app.lang == 'ta' ? ['திங்கள்', 'செவ்வாய்', 'புதன்', 'வியாழன்', 'வெள்ளி', 'சனி', 'ஞாயிறு'] : ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "5h 20m" from minutes
String _dur(int? m) {
  if (m == null || m < 0) return '';
  final h = m ~/ 60;
  final r = m % 60;
  if (h == 0) return '${r}m';
  return r == 0 ? '${h}h' : '${h}h ${r}m';
}

/// Does the train run on the day the passenger is looking at? [dayNo] = the day number of the stop on the train's own timeline (1 = start day).
bool _runsOn(String runDays, DateTime date, int dayNo) {
  if (runDays.length != 7) return true;
  final origin = DateTime(date.year, date.month, date.day).subtract(Duration(days: (dayNo < 1 ? 1 : dayNo) - 1));
  return runDays[origin.weekday - 1] == '1';
}

class TrainScreen extends StatefulWidget {
  const TrainScreen({super.key});

  @override
  State<TrainScreen> createState() => _TrainScreenState();
}

class _TrainScreenState extends State<TrainScreen> {
  List<Map<String, dynamic>> _stations = [];
  Map<String, dynamic> _settings = {};
  bool _loading = true;
  String? _err;

  int _tab = 0; // 0 between stations, 1 station board, 2 find a train
  int? _fromId;
  int? _toId;
  int _dayOffset = 0; // 0 = today
  bool _showAllDays = false;

  // between
  List<Map<String, dynamic>> _results = [];
  bool _searching = false;
  bool _searched = false;
  String? _searchErr;

  // board
  int? _boardId;
  bool _departures = true;
  List<Map<String, dynamic>> _board = [];
  bool _boardLoading = false;
  String? _boardErr;

  // find
  final TextEditingController _q = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>> _found = [];
  bool _finding = false;
  String _lastQ = '';

  DateTime get _date {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day).add(Duration(days: _dayOffset));
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await BusApi.get('/train/home') as Map<String, dynamic>;
      if (!mounted) return;
      final st = _rows(r['stations']);
      final sets = r['settings'] is Map ? Map<String, dynamic>.from(r['settings'] as Map) : <String, dynamic>{};
      setState(() {
        _stations = st;
        _settings = sets;
        _loading = false;
        _err = null;
        final code = _s(sets['Trains.HomeStation']).toUpperCase();
        final home = st.where((x) => _s(x['code']).toUpperCase() == code).toList();
        if (_fromId == null && home.isNotEmpty) _fromId = _int(home.first['stationId']);
        _boardId ??= home.isNotEmpty ? _int(home.first['stationId']) : (st.isNotEmpty ? _int(st.first['stationId']) : null);
      });
      if (_tab == 1) _loadBoard();
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _err = BusApi.friendly(e);
        });
      }
    }
  }

  Map<String, dynamic>? _station(int? id) {
    if (id == null) return null;
    for (final s in _stations) {
      if (_int(s['stationId']) == id) return s;
    }
    return null;
  }

  String _stName(int? id) {
    final s = _station(id);
    return s == null ? '' : _t(s, 'nameEn', 'nameTa');
  }

  // ---------- data ----------
  Future<void> _search() async {
    if (_fromId == null || _toId == null) return;
    if (_fromId == _toId) {
      setState(() {
        _searchErr = app.tr('Choose two different stations.', 'இரண்டு வெவ்வேறு நிலையங்களைத் தேர்ந்தெடுக்கவும்.');
        _searched = false;
        _results = [];
      });
      return;
    }
    setState(() {
      _searching = true;
      _searchErr = null;
    });
    try {
      final r = await BusApi.get('/train/search?fromId=$_fromId&toId=$_toId');
      if (!mounted) return;
      setState(() {
        _results = _rows(r);
        _searching = false;
        _searched = true;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _searching = false;
          _searchErr = BusApi.friendly(e);
        });
      }
    }
  }

  Future<void> _loadBoard() async {
    if (_boardId == null) return;
    setState(() {
      _boardLoading = true;
      _boardErr = null;
    });
    try {
      final r = await BusApi.get('/train/board?stationId=$_boardId');
      if (!mounted) return;
      setState(() {
        _board = _rows(r);
        _boardLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _boardLoading = false;
          _boardErr = BusApi.friendly(e);
        });
      }
    }
  }

  void _onQuery(String v) {
    _debounce?.cancel();
    final q = v.trim();
    if (q.length < 2) {
      setState(() {
        _found = [];
        _lastQ = '';
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      setState(() => _finding = true);
      try {
        final r = await BusApi.get('/train/find?q=${Uri.encodeQueryComponent(q)}');
        if (!mounted) return;
        setState(() {
          _found = _rows(r);
          _finding = false;
          _lastQ = q;
        });
      } catch (_) {
        if (mounted) setState(() => _finding = false);
      }
    });
  }

  void _swap() {
    setState(() {
      final a = _fromId;
      _fromId = _toId;
      _toId = a;
    });
    if (_fromId != null && _toId != null) _search();
  }

  Future<void> _pick(bool from) async {
    final id = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => _StationPicker(stations: _stations, title: from ? app.tr('From station', 'புறப்படும் நிலையம்') : app.tr('To station', 'சேரும் நிலையம்')),
    );
    if (id == null || !mounted) return;
    setState(() {
      if (from) {
        _fromId = id;
      } else {
        _toId = id;
      }
    });
    if (_fromId != null && _toId != null) _search();
  }

  Future<void> _pickBoard() async {
    final id = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => _StationPicker(stations: _stations, title: app.tr('Station', 'நிலையம்')),
    );
    if (id == null || !mounted) return;
    setState(() => _boardId = id);
    _loadBoard();
  }

  void _open(Map<String, dynamic> t) {
    final id = _int(t['trainId']);
    if (id == null) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => TrainDetailScreen(trainId: id, settings: _settings)));
  }

  // ---------- build ----------
  @override
  Widget build(BuildContext context) {
    final pc = Theme.of(context).colorScheme.primary;
    final sys = MediaQuery.textScalerOf(context).scale(1.0);
    final base = sys > 1.0 ? 1.0 : sys;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(base * (app.lang == 'ta' ? 0.9 : 1.0))),
        child: Scaffold(
          backgroundColor: _kBg,
          body: Column(children: [
            _header(pc),
            Expanded(child: _loading ? const Center(child: CircularProgressIndicator()) : (_err != null && _stations.isEmpty) ? _errBox() : _content(pc)),
          ]),
        ),
      ),
    );
  }

  Widget _errBox() {
    return ListView(padding: const EdgeInsets.all(30), children: [
      const SizedBox(height: 100),
      Text(_err ?? '', textAlign: TextAlign.center, style: ts(13, color: kRed)),
      const SizedBox(height: 12),
      Center(
        child: TextButton(
          onPressed: () {
            setState(() => _loading = true);
            _load();
          },
          child: Text(app.tr('Try again', 'மீண்டும் முயற்சி')),
        ),
      ),
    ]);
  }

  Widget _header(Color pc) {
    final ta = app.lang == 'ta';
    Widget langBtn(String code, String label, bool on) => GestureDetector(
          onTap: () => app.setLang(code),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
            decoration: BoxDecoration(color: on ? pc : Colors.transparent, borderRadius: BorderRadius.circular(16)),
            child: Text(label, style: ts(11, weight: FontWeight.w800, color: on ? Colors.white : kMuted)),
          ),
        );
    return Container(
      padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 8, 16, 12),
      decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: Color(0xFFE0F2FE)))),
      child: Row(children: [
        GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: _kBg, borderRadius: BorderRadius.circular(14), border: Border.all(color: _kEdge)),
            child: Icon(Icons.arrow_back_rounded, size: 19, color: pc),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('I ❤️ APK • ${app.tr('Aruppukottai', 'அருப்புக்கோட்டை')}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(10.5, weight: FontWeight.w800, color: pc)),
            Text(app.tr('Train Timings', 'ரயில் நேரங்கள்'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(18, weight: FontWeight.w800)),
          ]),
        ),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: _kEdge)),
          child: Row(children: [langBtn('ta', 'தமிழ்', ta), langBtn('en', 'English', !ta)]),
        ),
      ]),
    );
  }

  Widget _content(Color pc) {
    final children = <Widget>[
      _tabs(pc),
      const SizedBox(height: 12),
      if (_tab == 0) ..._betweenTab(pc),
      if (_tab == 1) ..._boardTab(pc),
      if (_tab == 2) ..._findTab(pc),
      ..._footer(pc),
    ];
    return RefreshIndicator(
      onRefresh: () async {
        await _load();
        if (_tab == 0) await _search();
        if (_tab == 1) await _loadBoard();
      },
      child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 14, 16, 28), children: children),
    );
  }

  Widget _tabs(Color pc) {
    Widget tab(int i, IconData icon, String label) {
      final on = _tab == i;
      return Expanded(
        child: GestureDetector(
          onTap: () {
            setState(() => _tab = i);
            if (i == 1 && _board.isEmpty) _loadBoard();
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(color: on ? pc : Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: on ? pc : _kEdge)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 19, color: on ? Colors.white : pc),
              const SizedBox(height: 3),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(11, weight: FontWeight.w800, color: on ? Colors.white : kInk)),
            ]),
          ),
        ),
      );
    }

    return Row(children: [
      tab(0, Icons.swap_horiz_rounded, app.tr('Between stations', 'நிலையங்களுக்கிடையே')),
      const SizedBox(width: 8),
      tab(1, Icons.location_city_rounded, app.tr('Station board', 'நிலைய அட்டவணை')),
      const SizedBox(width: 8),
      tab(2, Icons.search_rounded, app.tr('Find a train', 'ரயில் தேடு')),
    ]);
  }

  // ---------- day chips ----------
  Widget _dayChips(Color pc) {
    final chips = <Widget>[];
    for (var i = 0; i < 7; i++) {
      final d = DateTime.now().add(Duration(days: i));
      final on = _dayOffset == i && !_showAllDays;
      final label = i == 0 ? app.tr('Today', 'இன்று') : i == 1 ? app.tr('Tomorrow', 'நாளை') : '${_dayLong[d.weekday - 1]} ${d.day}';
      chips.add(Padding(
        padding: const EdgeInsets.only(right: 7),
        child: GestureDetector(
          onTap: () => setState(() {
            _dayOffset = i;
            _showAllDays = false;
          }),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(color: on ? pc : Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: on ? pc : _kEdge)),
            child: Text(label, style: ts(12, weight: FontWeight.w700, color: on ? Colors.white : kInk)),
          ),
        ),
      ));
    }
    chips.add(GestureDetector(
      onTap: () => setState(() => _showAllDays = !_showAllDays),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(color: _showAllDays ? pc : Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: _showAllDays ? pc : _kEdge)),
        child: Text(app.tr('All days', 'எல்லா நாட்கள்'), style: ts(12, weight: FontWeight.w700, color: _showAllDays ? Colors.white : kInk)),
      ),
    ));
    return SizedBox(height: 36, child: ListView(scrollDirection: Axis.horizontal, children: chips));
  }

  // ---------- between stations ----------
  List<Widget> _betweenTab(Color pc) {
    final shown = _showAllDays ? _results : _results.where((t) => _runsOn(_s(t['runDays']), _date, _int(t['fromDay']) ?? 1)).toList();
    return [
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _kEdge)),
        child: Row(children: [
          Expanded(
            child: Column(children: [
              _stationBtn(pc, app.tr('From', 'இருந்து'), _fromId, () => _pick(true)),
              const SizedBox(height: 8),
              _stationBtn(pc, app.tr('To', 'வரை'), _toId, () => _pick(false)),
            ]),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: _swap,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: _kBg, shape: BoxShape.circle, border: Border.all(color: _kEdge)),
              child: Icon(Icons.swap_vert_rounded, color: pc),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      _dayChips(pc),
      const SizedBox(height: 12),
      if (_searching) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
      if (!_searching && _searchErr != null) _note(_searchErr!, kRed),
      if (!_searching && _searchErr == null && (_fromId == null || _toId == null))
        _note(app.tr('Choose the From and To stations to see the trains.', 'ரயில்களைப் பார்க்க புறப்படும் / சேரும் நிலையங்களைத் தேர்ந்தெடுக்கவும்.'), kMuted),
      if (!_searching && _searchErr == null && _searched && _fromId != null && _toId != null && _results.isEmpty)
        _note(app.tr('No train is listed between these stations yet.', 'இந்த நிலையங்களுக்கிடையே இன்னும் ரயில் பட்டியலிடப்படவில்லை.'), kMuted),
      if (!_searching && _searched && _results.isNotEmpty && shown.isEmpty)
        _note(app.tr('No train runs on this day. Pick another day or "All days".', 'இந்த நாளில் ரயில் இல்லை. வேறு நாள் அல்லது "எல்லா நாட்கள்" தேர்ந்தெடுக்கவும்.'), kMuted),
      if (!_searching && shown.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 8, left: 2),
          child: Text(app.tr('${shown.length} trains • ${_stName(_fromId)} → ${_stName(_toId)}', '${shown.length} ரயில்கள் • ${_stName(_fromId)} → ${_stName(_toId)}'), style: ts(12.5, weight: FontWeight.w800)),
        ),
      if (!_searching) for (final t in shown) _resultCard(pc, t),
    ];
  }

  Widget _stationBtn(Color pc, String label, int? id, VoidCallback onTap) {
    final name = _stName(id);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: _kBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: _kEdge)),
        child: Row(children: [
          SizedBox(width: 46, child: Text(label, style: ts(11, weight: FontWeight.w800, color: pc))),
          Expanded(
            child: Text(name.isEmpty ? app.tr('Choose station', 'நிலையம் தேர்வு') : name,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14, weight: FontWeight.w700, color: name.isEmpty ? kMuted : kInk)),
          ),
          Icon(Icons.expand_more_rounded, size: 20, color: kMuted),
        ]),
      ),
    );
  }

  Widget _note(String text, Color c) {
    return Padding(padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 10), child: Text(text, textAlign: TextAlign.center, style: ts(12.5, color: c, height: 1.4)));
  }

  Widget _daysRow(String rd, Color pc) {
    final dots = <Widget>[];
    for (var i = 0; i < 7; i++) {
      final on = rd.length == 7 && rd[i] == '1';
      dots.add(Container(
        width: 17,
        height: 17,
        margin: const EdgeInsets.only(right: 3),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: on ? pc.withOpacity(0.14) : Colors.transparent, borderRadius: BorderRadius.circular(5)),
        child: Text(_dayShort[i], style: ts(9.5, weight: FontWeight.w800, color: on ? pc : const Color(0xFFB5BCC6))),
      ));
    }
    return Row(mainAxisSize: MainAxisSize.min, children: dots);
  }

  Widget _typeTag(Color pc, String type) {
    if (type.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: pc.withOpacity(0.10), borderRadius: BorderRadius.circular(6)),
      child: Text(type, style: ts(9.5, weight: FontWeight.w800, color: pc)),
    );
  }

  Widget _card({required Color pc, required Map<String, dynamic> t, required Widget middle}) {
    return GestureDetector(
      onTap: () => _open(t),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _kEdge)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: pc, borderRadius: BorderRadius.circular(7)),
              child: Text(_s(t['trainNo']), style: ts(11.5, weight: FontWeight.w800, color: Colors.white)),
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(_t(t, 'nameEn', 'nameTa'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14, weight: FontWeight.w800))),
            _typeTag(pc, _s(t['trainType'])),
          ]),
          const SizedBox(height: 10),
          middle,
          const SizedBox(height: 9),
          Row(children: [
            _daysRow(_s(t['runDays']), pc),
            const Spacer(),
            Icon(Icons.chevron_right_rounded, size: 20, color: kMuted),
          ]),
        ]),
      ),
    );
  }

  Widget _resultCard(Color pc, Map<String, dynamic> t) {
    final dep = _s(t['fromDep']);
    final arr = _s(t['toArr']);
    final plus = (_int(t['toDay']) ?? 1) - (_int(t['fromDay']) ?? 1);
    final km = _int(t['distanceKm']);
    final dur = _dur(_int(t['durationMin']));
    return _card(
      pc: pc,
      t: t,
      middle: Row(children: [
        Text(dep.isEmpty ? '--:--' : dep, style: ts(21, weight: FontWeight.w800)),
        Expanded(
          child: Column(children: [
            Text(dur, style: ts(11, weight: FontWeight.w700, color: kMuted)),
            Row(children: [
              Expanded(child: Container(height: 1.5, color: _kEdge)),
              Icon(Icons.train_rounded, size: 15, color: pc),
              Expanded(child: Container(height: 1.5, color: _kEdge)),
            ]),
            if (km != null && km > 0) Text('$km km', style: ts(10.5, color: kMuted)),
          ]),
        ),
        Text(arr.isEmpty ? '--:--' : arr, style: ts(21, weight: FontWeight.w800)),
        if (plus > 0) Padding(padding: const EdgeInsets.only(left: 3, bottom: 8), child: Text('+$plus', style: ts(10.5, weight: FontWeight.w800, color: kRed))),
      ]),
    );
  }

  // ---------- station board ----------
  List<Widget> _boardTab(Color pc) {
    final list = <Map<String, dynamic>>[];
    for (final t in _board) {
      if (_departures && _int(t['isLast']) == 1) continue;
      if (!_departures && _int(t['isOrigin']) == 1) continue;
      if (_showAllDays || _runsOn(_s(t['runDays']), _date, _int(t['dayNo']) ?? 1)) list.add(t);
    }
    return [
      _stationBtn(pc, app.tr('Station', 'நிலையம்'), _boardId, _pickBoard),
      const SizedBox(height: 10),
      Row(children: [
        _seg(pc, app.tr('Departures', 'புறப்பாடு'), _departures, () => setState(() => _departures = true)),
        const SizedBox(width: 8),
        _seg(pc, app.tr('Arrivals', 'வருகை'), !_departures, () => setState(() => _departures = false)),
      ]),
      const SizedBox(height: 12),
      _dayChips(pc),
      const SizedBox(height: 12),
      if (_boardLoading) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
      if (!_boardLoading && _boardErr != null) _note(_boardErr!, kRed),
      if (!_boardLoading && _boardErr == null && list.isEmpty)
        _note(_board.isEmpty ? app.tr('No train is listed for this station yet.', 'இந்த நிலையத்துக்கு இன்னும் ரயில் பட்டியலிடப்படவில்லை.') : app.tr('No train on this day. Try "All days".', 'இந்த நாளில் ரயில் இல்லை. "எல்லா நாட்கள்" முயற்சிக்கவும்.'), kMuted),
      if (!_boardLoading) for (final t in list) _boardCard(pc, t),
    ];
  }

  Widget _seg(Color pc, String label, bool on, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: on ? pc.withOpacity(0.12) : Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: on ? pc : _kEdge)),
          child: Text(label, style: ts(13, weight: FontWeight.w800, color: on ? pc : kInk)),
        ),
      ),
    );
  }

  Widget _boardCard(Color pc, Map<String, dynamic> t) {
    final dep = _s(t['dep']);
    final arr = _s(t['arr']);
    final time = _departures ? (dep.isEmpty ? arr : dep) : (arr.isEmpty ? dep : arr);
    final origin = _int(t['isOrigin']) == 1;
    final last = _int(t['isLast']) == 1;
    final dest = app.tr('To ${_t(t, 'destEn', 'destTa')}', '${_t(t, 'destTa', 'destEn')} நோக்கி');
    final from = app.tr('From ${_t(t, 'originEn', 'originTa')}', '${_t(t, 'originTa', 'originEn')} இலிருந்து');
    return _card(
      pc: pc,
      t: t,
      middle: Row(children: [
        Text(time.isEmpty ? '--:--' : time, style: ts(24, weight: FontWeight.w800)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_departures ? dest : from, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(12.5, weight: FontWeight.w700)),
            if (origin || last)
              Text(origin ? app.tr('Starts here', 'இங்கிருந்து தொடங்குகிறது') : app.tr('Ends here', 'இங்கு முடிகிறது'), style: ts(11, weight: FontWeight.w700, color: pc)),
            if (!origin && !last && dep.isNotEmpty && arr.isNotEmpty && dep != arr)
              Text(app.tr('Arr $arr • Dep $dep', 'வருகை $arr • புறப்பாடு $dep'), style: ts(11, color: kMuted)),
          ]),
        ),
      ]),
    );
  }

  // ---------- find ----------
  List<Widget> _findTab(Color pc) {
    return [
      Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: _kEdge)),
        child: TextField(
          controller: _q,
          onChanged: _onQuery,
          textInputAction: TextInputAction.search,
          style: ts(14, weight: FontWeight.w600),
          decoration: InputDecoration(
            hintText: app.tr('Train number or name', 'ரயில் எண் அல்லது பெயர்'),
            hintStyle: ts(14, color: kMuted),
            prefixIcon: Icon(Icons.search_rounded, color: pc),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      ),
      const SizedBox(height: 12),
      if (_finding) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
      if (!_finding && _q.text.trim().length < 2)
        _note(app.tr('Type at least 2 letters or the train number.', 'குறைந்தது 2 எழுத்துகள் அல்லது ரயில் எண்ணை உள்ளிடவும்.'), kMuted),
      if (!_finding && _q.text.trim().length >= 2 && _lastQ.isNotEmpty && _found.isEmpty)
        _note(app.tr('No train found.', 'ரயில் கிடைக்கவில்லை.'), kMuted),
      if (!_finding)
        for (final t in _found)
          _card(
            pc: pc,
            t: t,
            middle: Text('${_t(t, 'originEn', 'originTa')}  →  ${_t(t, 'destEn', 'destTa')}', maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(13, weight: FontWeight.w700)),
          ),
    ];
  }

  // ---------- notice ----------
  List<Widget> _footer(Color pc) {
    final notice = app.lang == 'ta' && _s(_settings['Trains.NoticeTa']).isNotEmpty ? _s(_settings['Trains.NoticeTa']) : _s(_settings['Trains.NoticeEn']);
    final live = _s(_settings['Trains.LiveUrl']);
    final upd = _s(_settings['Trains.UpdatedOn']);
    return [
      const SizedBox(height: 8),
      if (notice.isNotEmpty)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: _kEdge)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.info_outline_rounded, size: 17, color: pc),
            const SizedBox(width: 8),
            Expanded(child: Text(notice, style: ts(11.5, color: kMuted, height: 1.4))),
          ]),
        ),
      if (live.isNotEmpty) ...[
        const SizedBox(height: 10),
        _liveBtn(pc, live),
      ],
      if (upd.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Center(child: Text(app.tr('Timetable updated: $upd', 'அட்டவணை புதுப்பிப்பு: $upd'), style: ts(10.5, color: kMuted)))),
    ];
  }
}

Widget _liveBtn(Color pc, String url) {
  return GestureDetector(
    onTap: () async {
      final u = Uri.tryParse(url);
      if (u != null) await launchUrl(u, mode: LaunchMode.externalApplication);
    },
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: pc.withOpacity(0.10), borderRadius: BorderRadius.circular(14), border: Border.all(color: pc)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.sensors_rounded, size: 18, color: pc),
        const SizedBox(width: 8),
        Text(app.tr('Live running status (NTES)', 'நேரலை ரயில் நிலை (NTES)'), style: ts(13, weight: FontWeight.w800, color: pc)),
      ]),
    ),
  );
}

/// Bottom sheet: pick a station (with search).
class _StationPicker extends StatefulWidget {
  final List<Map<String, dynamic>> stations;
  final String title;
  const _StationPicker({required this.stations, required this.title});

  @override
  State<_StationPicker> createState() => _StationPickerState();
}

class _StationPickerState extends State<_StationPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase();
    final list = widget.stations.where((s) => q.isEmpty || '${_s(s['nameEn'])} ${_s(s['nameTa'])} ${_s(s['code'])}'.toLowerCase().contains(q)).toList();
    final h = MediaQuery.of(context).size.height * 0.72;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: h,
        child: Column(children: [
          const SizedBox(height: 10),
          Container(width: 40, height: 4, decoration: BoxDecoration(color: kLine, borderRadius: BorderRadius.circular(2))),
          Padding(padding: const EdgeInsets.fromLTRB(18, 12, 18, 6), child: Align(alignment: Alignment.centerLeft, child: Text(widget.title, style: ts(16, weight: FontWeight.w800)))),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: TextField(
              onChanged: (v) => setState(() => _q = v),
              decoration: InputDecoration(
                hintText: app.tr('Search station or code', 'நிலையம் அல்லது குறியீடு தேடு'),
                prefixIcon: const Icon(Icons.search_rounded),
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? Center(child: Text(app.tr('No station found', 'நிலையம் இல்லை'), style: ts(13, color: kMuted)))
                : ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final s = list[i];
                      final n = _int(s['trainCount']) ?? 0;
                      return ListTile(
                        leading: Container(
                          width: 46,
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: _kBg, borderRadius: BorderRadius.circular(8), border: Border.all(color: _kEdge)),
                          child: Text(_s(s['code']), style: ts(11, weight: FontWeight.w800)),
                        ),
                        title: Text(_t(s, 'nameEn', 'nameTa'), style: ts(14, weight: FontWeight.w700)),
                        subtitle: Text(app.tr('$n trains', '$n ரயில்கள்'), style: ts(11, color: kMuted)),
                        onTap: () => Navigator.pop(context, _int(s['stationId'])),
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }
}

/// One train with all its stops, as a timeline.
class TrainDetailScreen extends StatefulWidget {
  final int trainId;
  final Map<String, dynamic> settings;
  const TrainDetailScreen({super.key, required this.trainId, required this.settings});

  @override
  State<TrainDetailScreen> createState() => _TrainDetailScreenState();
}

class _TrainDetailScreenState extends State<TrainDetailScreen> {
  Map<String, dynamic>? _train;
  List<Map<String, dynamic>> _stops = [];
  bool _loading = true;
  String? _err;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _err = null;
    });
    try {
      final r = await BusApi.get('/train/${widget.trainId}') as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _train = r['train'] is Map ? Map<String, dynamic>.from(r['train'] as Map) : null;
        _stops = _rows(r['stops']);
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _err = BusApi.friendly(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pc = Theme.of(context).colorScheme.primary;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => Scaffold(
        backgroundColor: _kBg,
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: kInk,
          elevation: 0,
          title: Text(_train == null ? app.tr('Train', 'ரயில்') : '${_s(_train!['trainNo'])} • ${_t(_train!, 'nameEn', 'nameTa')}', style: ts(16, weight: FontWeight.w800)),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : (_err != null || _train == null)
                ? Center(child: Padding(padding: const EdgeInsets.all(30), child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_err ?? app.tr('This train is not available.', 'இந்த ரயில் கிடைக்கவில்லை.'), textAlign: TextAlign.center, style: ts(13, color: kRed)),
                    TextButton(onPressed: _load, child: Text(app.tr('Try again', 'மீண்டும் முயற்சி'))),
                  ])))
                : _body(pc),
      ),
    );
  }

  Widget _body(Color pc) {
    final t = _train!;
    final rd = _s(t['runDays']);
    final note = _t(t, 'noteEn', 'noteTa');
    final notice = app.lang == 'ta' && _s(widget.settings['Trains.NoticeTa']).isNotEmpty ? _s(widget.settings['Trains.NoticeTa']) : _s(widget.settings['Trains.NoticeEn']);
    final live = _s(widget.settings['Trains.LiveUrl']);
    final days = <String>[];
    for (var i = 0; i < 7 && rd.length == 7; i++) {
      if (rd[i] == '1') days.add(_dayLong[i]);
    }
    final daily = rd == '1111111';
    return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 28), children: [
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _kEdge)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_t(t, 'nameEn', 'nameTa'), style: ts(17, weight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('${_s(t['trainNo'])} • ${_s(t['trainType'])}', style: ts(12, weight: FontWeight.w700, color: pc)),
          const SizedBox(height: 10),
          Text(app.tr('Runs on', 'ஓடும் நாட்கள்'), style: ts(11, weight: FontWeight.w800, color: kMuted)),
          const SizedBox(height: 4),
          Text(daily ? app.tr('Daily', 'தினமும்') : days.join(', '), style: ts(13, weight: FontWeight.w700)),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(note, style: ts(12, color: kMuted, height: 1.4)),
          ],
        ]),
      ),
      const SizedBox(height: 14),
      Text(app.tr('Stops (${_stops.length})', 'நிறுத்தங்கள் (${_stops.length})'), style: ts(14, weight: FontWeight.w800)),
      const SizedBox(height: 8),
      for (var i = 0; i < _stops.length; i++) _stopRow(pc, i),
      if (notice.isNotEmpty) ...[
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline_rounded, size: 17, color: pc),
          const SizedBox(width: 8),
          Expanded(child: Text(notice, style: ts(11.5, color: kMuted, height: 1.4))),
        ]),
      ],
      if (live.isNotEmpty) ...[
        const SizedBox(height: 12),
        _liveBtn(pc, live),
      ],
    ]);
  }

  Widget _stopRow(Color pc, int i) {
    final s = _stops[i];
    final first = i == 0;
    final last = i == _stops.length - 1;
    final arr = _s(s['arr']);
    final dep = _s(s['dep']);
    final day = _int(s['dayNo']) ?? 1;
    final km = _int(s['distanceKm']);
    final end = first || last;
    final times = first
        ? (dep.isEmpty ? '' : app.tr('Dep $dep', 'புறப்பாடு $dep'))
        : last
            ? (arr.isEmpty ? '' : app.tr('Arr $arr', 'வருகை $arr'))
            : (arr.isNotEmpty && dep.isNotEmpty && arr != dep ? '$arr  →  $dep' : (arr.isNotEmpty ? arr : dep));
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 26,
          child: Column(children: [
            Expanded(flex: 1, child: Container(width: 2, color: first ? Colors.transparent : _kEdge)),
            Container(
              width: end ? 14 : 10,
              height: end ? 14 : 10,
              decoration: BoxDecoration(color: end ? pc : Colors.white, shape: BoxShape.circle, border: Border.all(color: pc, width: 2)),
            ),
            Expanded(flex: 1, child: Container(width: 2, color: last ? Colors.transparent : _kEdge)),
          ]),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_t(s, 'nameEn', 'nameTa'), style: ts(13.5, weight: end ? FontWeight.w800 : FontWeight.w600)),
                  Text(_s(s['code']) + (km != null ? ' • $km km' : ''), style: ts(10.5, color: kMuted)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(times, style: ts(13, weight: FontWeight.w800)),
                if (day > 1) Text(app.tr('Day $day', 'நாள் $day'), style: ts(10, weight: FontWeight.w800, color: kRed)),
              ]),
            ]),
          ),
        ),
      ]),
    );
  }
}
