import 'package:flutter/material.dart';

import '../app_state.dart';
import '../auth/auth_guard.dart';
import '../bus/bus_api.dart';
import '../new_header.dart';
import '../screen_header.dart';
import '../theme.dart';
import 'train_repo.dart';
import 'train_screen.dart';

/// Train Timings: a signed-in user can add a train with its stops and times, change it later, or remove it.
/// No approval is needed: it shows in the app at once (the admin can still edit or delete anything).

/// Opens the "add a train" page. Guests are asked to register first. Returns true when a train was saved.
Future<bool> openAddTrain(BuildContext context, {int? trainId}) async {
  final ok = await requireLogin(
    context,
    whyEn: 'To add or change a train you must be registered, so we know who added it. You can still search and view all trains as a guest.',
    whyTa: 'ரயிலைச் சேர்க்க அல்லது மாற்ற நீங்கள் பதிவு செய்திருக்க வேண்டும். விருந்தினராக ரயில்களைத் தேடலாம், பார்க்கலாம்.',
  );
  if (!ok || !context.mounted) return false;
  final saved = await Navigator.push<bool>(context, MaterialPageRoute<bool>(builder: (_) => AddTrainScreen(trainId: trainId)));
  return saved == true;
}

Future<void> openMyTrains(BuildContext context) async {
  final ok = await requireLogin(
    context,
    whyEn: 'Please log in to see the trains you added.',
    whyTa: 'நீங்கள் சேர்த்த ரயில்களைப் பார்க்க உள்நுழையுங்கள்.',
  );
  if (!ok || !context.mounted) return;
  await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const MyTrainsScreen()));
}

const List<String> _types = ['Express', 'Superfast', 'Passenger', 'Mail', 'Intercity', 'Vande Bharat', 'Special'];

class _Stop {
  int? stationId;
  int? arr; // minutes after midnight
  int? dep;
  _Stop({this.stationId, this.arr, this.dep});
}

String _hhmm(int? m) {
  if (m == null) return '';
  final h = (m ~/ 60).toString().padLeft(2, '0');
  final mm = (m % 60).toString().padLeft(2, '0');
  return '$h:$mm';
}

int? _parse(String s) {
  final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(s.trim());
  if (m == null) return null;
  return int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
}

Widget _topBar(BuildContext context, String title) => SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
        child: Row(children: [
          HeaderButton(icon: Icons.arrow_back_rounded, onTap: () => Navigator.maybePop(context)),
          const SizedBox(width: 12),
          Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: tts(20, weight: FontWeight.w800))),
        ]),
      ),
    );

// ===================================================================== ADD / EDIT

class AddTrainScreen extends StatefulWidget {
  final int? trainId;
  const AddTrainScreen({super.key, this.trainId});

  @override
  State<AddTrainScreen> createState() => _AddTrainScreenState();
}

class _AddTrainScreenState extends State<AddTrainScreen> {
  final _no = TextEditingController();
  final _nameEn = TextEditingController();
  final _nameTa = TextEditingController();
  final _note = TextEditingController();
  String _type = 'Express';
  final List<bool> _days = List<bool>.filled(7, true);
  final List<_Stop> _stops = [_Stop(), _Stop()];
  bool _loading = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    trainRepo.load();
    if (widget.trainId != null) _loadExisting();
  }

  @override
  void dispose() {
    for (final c in [_no, _nameEn, _nameTa, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadExisting() async {
    setState(() => _loading = true);
    try {
      final r = await BusApi.get('/train/${widget.trainId}') as Map<String, dynamic>;
      final t = Map<String, dynamic>.from(r['train'] as Map);
      final stops = tRows(r['stops']);
      if (!mounted) return;
      setState(() {
        _no.text = tS(t['trainNo']);
        _nameEn.text = tS(t['nameEn']);
        _nameTa.text = tS(t['nameTa']);
        _note.text = tS(t['noteEn']);
        _type = _types.contains(tS(t['trainType'])) ? tS(t['trainType']) : 'Express';
        final rd = tS(t['runDays']);
        for (var i = 0; i < 7; i++) {
          _days[i] = rd.length == 7 ? rd[i] == '1' : true;
        }
        _stops
          ..clear()
          ..addAll(stops.map((s) => _Stop(stationId: tInt(s['stationId']), arr: _parse(tS(s['arr'])), dep: _parse(tS(s['dep'])))));
        if (_stops.length < 2) {
          while (_stops.length < 2) {
            _stops.add(_Stop());
          }
        }
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _toast(BusApi.friendly(e));
      }
    }
  }

  void _toast(String t) {
    final m = ScaffoldMessenger.of(context);
    m.hideCurrentSnackBar();
    m.showSnackBar(SnackBar(content: Text(t), behavior: SnackBarBehavior.floating));
  }

  Future<void> _pickStation(int i) async {
    final id = await pickTrainStation(context, app.tr('Station', 'நிலையம்'), allowAdd: true);
    if (id != null) setState(() => _stops[i].stationId = id);
  }

  Future<void> _pickTime(int i, bool arrival) async {
    final cur = arrival ? _stops[i].arr : _stops[i].dep;
    final init = cur == null ? const TimeOfDay(hour: 6, minute: 0) : TimeOfDay(hour: cur ~/ 60, minute: cur % 60);
    final t = await showTimePicker(
      context: context,
      initialTime: init,
      helpText: arrival ? app.tr('Arrival time', 'வரும் நேரம்') : app.tr('Departure time', 'புறப்படும் நேரம்'),
      builder: (ctx, child) => MediaQuery(data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true), child: child ?? const SizedBox.shrink()),
    );
    if (t == null) return;
    setState(() {
      if (arrival) {
        _stops[i].arr = t.hour * 60 + t.minute;
      } else {
        _stops[i].dep = t.hour * 60 + t.minute;
      }
    });
  }

  void _move(int i, int d) {
    final j = i + d;
    if (j < 0 || j >= _stops.length) return;
    setState(() {
      final t = _stops[i];
      _stops[i] = _stops[j];
      _stops[j] = t;
    });
  }

  void _remove(int i) {
    if (_stops.length <= 2) {
      _toast(app.tr('A train needs at least 2 stops.', 'ஒரு ரயிலுக்கு குறைந்தது 2 நிறுத்தங்கள் வேண்டும்.'));
      return;
    }
    setState(() => _stops.removeAt(i));
  }

  void _addMiddle() => setState(() => _stops.insert(_stops.length - 1, _Stop()));

  /// Day 1 = the day the train starts. When the clock goes back (after midnight) the day number goes up.
  List<Map<String, dynamic>> _payloadStops() {
    var day = 1;
    var prev = -1;
    final out = <Map<String, dynamic>>[];
    for (var i = 0; i < _stops.length; i++) {
      final s = _stops[i];
      final first = i == 0;
      final last = i == _stops.length - 1;
      final a = first ? null : s.arr;
      final d = last ? null : s.dep;
      final t1 = a ?? d ?? 0;
      if (prev >= 0 && t1 < prev) day++;
      out.add({'stationId': s.stationId, 'arr': _hhmm(a), 'dep': _hhmm(d), 'dayNo': day});
      prev = t1;
      if (a != null && d != null && d < a) day++;
      if (d != null) prev = d;
    }
    return out;
  }

  String? _check() {
    if (_no.text.trim().isEmpty) return app.tr('Enter the train number.', 'ரயில் எண்ணை உள்ளிடுங்கள்.');
    if (!RegExp(r'^[A-Za-z0-9]{1,10}$').hasMatch(_no.text.trim())) return app.tr('Train number: letters and numbers only.', 'ரயில் எண்: எழுத்துகள், எண்கள் மட்டும்.');
    if (_nameEn.text.trim().isEmpty && _nameTa.text.trim().isEmpty) return app.tr('Enter the train name.', 'ரயில் பெயரை உள்ளிடுங்கள்.');
    if (!_days.contains(true)) return app.tr('Choose the days the train runs.', 'ரயில் ஓடும் நாட்களைத் தேர்ந்தெடுங்கள்.');
    final ids = <int>{};
    for (var i = 0; i < _stops.length; i++) {
      final s = _stops[i];
      final n = i + 1;
      if (s.stationId == null) return app.tr('Choose the station for stop $n.', 'நிறுத்தம் $n க்கான நிலையத்தைத் தேர்ந்தெடுங்கள்.');
      if (!ids.add(s.stationId!)) return app.tr('A station is listed twice (stop $n).', 'ஒரு நிலையம் இரண்டு முறை உள்ளது (நிறுத்தம் $n).');
      if (i == 0 && s.dep == null) return app.tr('Set the departure time of the first station.', 'முதல் நிலையத்தின் புறப்படும் நேரத்தை அமைக்கவும்.');
      if (i == _stops.length - 1 && s.arr == null) return app.tr('Set the arrival time of the last station.', 'கடைசி நிலையத்தின் வரும் நேரத்தை அமைக்கவும்.');
      if (i > 0 && i < _stops.length - 1 && s.arr == null && s.dep == null) return app.tr('Set a time for stop $n.', 'நிறுத்தம் $n க்கு நேரம் அமைக்கவும்.');
    }
    return null;
  }

  Future<void> _save() async {
    final err = _check();
    if (err != null) {
      _toast(err);
      return;
    }
    setState(() => _saving = true);
    try {
      final body = <String, dynamic>{
        'trainNo': _no.text.trim(),
        'nameEn': _nameEn.text.trim().isEmpty ? _nameTa.text.trim() : _nameEn.text.trim(),
        'nameTa': _nameTa.text.trim(),
        'trainType': _type,
        'runDays': _days.map((e) => e ? '1' : '0').join(),
        'noteEn': _note.text.trim(),
        'stops': _payloadStops(),
      };
      if (widget.trainId == null) {
        await BusApi.post('/train/mine', body);
      } else {
        await BusApi.post('/train/mine/${widget.trainId}', body);
      }
      if (!mounted) return;
      _toast(app.tr('Saved! The train is in the app now.', 'சேமிக்கப்பட்டது! ரயில் இப்போது ஆப்பில் உள்ளது.'));
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _toast(BusApi.friendly(e));
      }
    }
  }

  InputDecoration _dec(String label, {String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        filled: true,
        fillColor: kNxSoft,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      );

  Widget _timeBtn(String label, int? v, VoidCallback onTap, VoidCallback onClear) {
    final has = v != null;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
          decoration: BoxDecoration(color: has ? kNxSoft : Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: has ? kNxNavy.withAlpha(90) : kNxBorder)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: tts(10.5, weight: FontWeight.w700, color: kNxMuted)),
                Text(has ? _hhmm(v) : '--:--', style: tts(17, weight: FontWeight.w900, color: has ? kNxInk : kNxMuted)),
              ]),
            ),
            if (has) GestureDetector(onTap: onClear, child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.close_rounded, size: 17, color: kNxMuted))),
          ]),
        ),
      ),
    );
  }

  Widget _stopCard(int i) {
    final s = _stops[i];
    final first = i == 0;
    final last = i == _stops.length - 1;
    final name = s.stationId == null ? '' : trainRepo.name(s.stationId);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kNxBorder)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: first ? kGreen : (last ? kRed : kNxNavy), shape: BoxShape.circle),
            child: Text('${i + 1}', style: tts(13, weight: FontWeight.w800, color: Colors.white)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GestureDetector(
              onTap: () => _pickStation(i),
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                decoration: BoxDecoration(color: kNxSoft, borderRadius: BorderRadius.circular(14)),
                child: Row(children: [
                  Expanded(
                    child: Text(
                      name.isEmpty ? (first ? app.tr('First station', 'முதல் நிலையம்') : last ? app.tr('Last station', 'கடைசி நிலையம்') : app.tr('Choose station', 'நிலையம் தேர்வு')) : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tts(15, weight: FontWeight.w800, color: name.isEmpty ? kNxMuted : kNxInk),
                    ),
                  ),
                  const Icon(Icons.expand_more_rounded, color: kNxMuted),
                ]),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          if (!first) _timeBtn(app.tr('Arrives', 'வருகை'), s.arr, () => _pickTime(i, true), () => setState(() => s.arr = null)),
          if (!first && !last) const SizedBox(width: 8),
          if (!last) _timeBtn(app.tr('Departs', 'புறப்பாடு'), s.dep, () => _pickTime(i, false), () => setState(() => s.dep = null)),
        ]),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          IconButton(visualDensity: VisualDensity.compact, tooltip: app.tr('Move up', 'மேலே'), onPressed: first ? null : () => _move(i, -1), icon: const Icon(Icons.arrow_upward_rounded, size: 20)),
          IconButton(visualDensity: VisualDensity.compact, tooltip: app.tr('Move down', 'கீழே'), onPressed: last ? null : () => _move(i, 1), icon: const Icon(Icons.arrow_downward_rounded, size: 20)),
          IconButton(visualDensity: VisualDensity.compact, tooltip: app.tr('Remove', 'நீக்கு'), onPressed: () => _remove(i), icon: const Icon(Icons.delete_outline_rounded, size: 21, color: kRed)),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([app, trainRepo]),
      builder: (context, _) {
        final editing = widget.trainId != null;
        return Scaffold(
          backgroundColor: Colors.white,
          body: Column(children: [
            _topBar(context, editing ? app.tr('Change train', 'ரயிலை மாற்று') : app.tr('Add train / timing', 'ரயில் / நேரம் சேர்')),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: kGreen.withAlpha(22), borderRadius: BorderRadius.circular(16)),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Icon(Icons.bolt_rounded, color: kGreen, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              app.tr('No approval needed: the train shows in the app as soon as you save. Please enter the real timings from the railway timetable.',
                                  'அனுமதி தேவையில்லை: சேமித்தவுடன் ரயில் ஆப்பில் தெரியும். ரயில்வே அட்டவணையில் உள்ள உண்மையான நேரங்களை மட்டும் உள்ளிடவும்.'),
                              style: tts(12.5, color: kNxMuted, height: 1.4),
                            ),
                          ),
                        ]),
                      ),
                      TrainSection2('Train', 'ரயில்'),
                      TextField(controller: _no, textCapitalization: TextCapitalization.characters, maxLength: 10, decoration: _dec(app.tr('Train number *', 'ரயில் எண் *'), hint: '12633').copyWith(counterText: '')),
                      const SizedBox(height: 10),
                      TextField(controller: _nameEn, maxLength: 100, decoration: _dec(app.tr('Train name (English) *', 'ரயில் பெயர் (ஆங்கிலம்) *'), hint: 'Kanniyakumari Express').copyWith(counterText: '')),
                      const SizedBox(height: 10),
                      TextField(controller: _nameTa, maxLength: 150, decoration: _dec(app.tr('Train name in Tamil (optional)', 'தமிழ் பெயர் (விருப்பம்)')).copyWith(counterText: '')),
                      const SizedBox(height: 12),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final t in _types)
                          ChoiceChip(
                            label: Text(t, style: tts(12.5, weight: FontWeight.w700, color: _type == t ? Colors.white : kNxInk)),
                            selected: _type == t,
                            selectedColor: kNxNavy,
                            showCheckmark: false,
                            onSelected: (_) => setState(() => _type = t),
                          ),
                      ]),
                      TrainSection2('Runs on', 'ஓடும் நாட்கள்'),
                      Row(children: [
                        for (var i = 0; i < 7; i++)
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setState(() => _days[i] = !_days[i]),
                              child: Container(
                                margin: EdgeInsets.only(right: i == 6 ? 0 : 6),
                                height: 46,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(color: _days[i] ? kNxNavy : kNxSoft, borderRadius: BorderRadius.circular(14)),
                                child: Text(tDayLong[i], maxLines: 1, style: tts(app.lang == 'ta' ? 9.5 : 11, weight: FontWeight.w800, color: _days[i] ? Colors.white : kNxMuted)),
                              ),
                            ),
                          ),
                      ]),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(onPressed: () => setState(() => _days.fillRange(0, 7, true)), child: Text(app.tr('Daily', 'தினமும்'))),
                      ),
                      TrainSection2('Stops, in running order', 'நிறுத்தங்கள் (ஓடும் வரிசையில்)'),
                      Text(
                        app.tr('Add the first and last station, then the stops in between. A train that goes past midnight is handled automatically.',
                            'முதல், கடைசி நிலையங்களைச் சேர்த்து, இடையில் உள்ள நிறுத்தங்களைச் சேர்க்கவும். நள்ளிரவைத் தாண்டினால் தானாகவே கணக்கிடப்படும்.'),
                        style: tts(12, color: kNxMuted, height: 1.4),
                      ),
                      const SizedBox(height: 10),
                      for (var i = 0; i < _stops.length; i++) _stopCard(i),
                      OutlinedButton.icon(
                        onPressed: _addMiddle,
                        icon: const Icon(Icons.add_circle_outline_rounded),
                        label: Text(app.tr('Add a stop in between', 'இடையில் ஒரு நிறுத்தம் சேர்')),
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                      ),
                      const SizedBox(height: 14),
                      TextField(controller: _note, maxLength: 200, decoration: _dec(app.tr('Note (optional)', 'குறிப்பு (விருப்பம்)'), hint: app.tr('e.g. Runs via Sivakasi', 'எ.கா. சிவகாசி வழியாக')).copyWith(counterText: '')),
                      const SizedBox(height: 18),
                      TrainButton(label: editing ? app.tr('Save changes', 'மாற்றங்களைச் சேமி') : app.tr('Save train', 'ரயிலைச் சேமி'), icon: Icons.check_rounded, onTap: _save, busy: _saving),
                    ]),
            ),
          ]),
        );
      },
    );
  }
}

/// Section title with English / Tamil text (picked at build time).
class TrainSection2 extends StatelessWidget {
  final String en;
  final String ta;
  const TrainSection2(this.en, this.ta, {super.key});

  @override
  Widget build(BuildContext context) => TrainSection(app.tr(en, ta));
}

// ===================================================================== MY ENTRIES

class MyTrainsScreen extends StatefulWidget {
  const MyTrainsScreen({super.key});

  @override
  State<MyTrainsScreen> createState() => _MyTrainsScreenState();
}

class _MyTrainsScreenState extends State<MyTrainsScreen> {
  List<Map<String, dynamic>> _rows = [];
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
      final r = await BusApi.get('/train/mine');
      if (!mounted) return;
      setState(() {
        _rows = tRows(r);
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

  Future<void> _delete(Map<String, dynamic> t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(app.tr('Remove this train?', 'இந்த ரயிலை நீக்கவா?')),
        content: Text('${tS(t['trainNo'])} ${tT(t, 'nameEn', 'nameTa')}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(app.tr('Cancel', 'ரத்து'))),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: kRed), onPressed: () => Navigator.pop(ctx, true), child: Text(app.tr('Remove', 'நீக்கு'))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await BusApi.post('/train/mine/${tInt(t['trainId'])}/delete', <String, dynamic>{});
      trainRepo.load(force: true);
      _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(BusApi.friendly(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => Scaffold(
        backgroundColor: Colors.white,
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: kNxNavy,
          foregroundColor: Colors.white,
          onPressed: () async {
            final saved = await openAddTrain(context);
            if (saved) {
              trainRepo.load(force: true);
              _load();
            }
          },
          icon: const Icon(Icons.add_rounded),
          label: Text(app.tr('Add train', 'ரயில் சேர்')),
        ),
        body: Column(children: [
          _topBar(context, app.tr('My entries', 'என் பதிவுகள்')),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 90), physics: const AlwaysScrollableScrollPhysics(), children: [
                if (_loading) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
                if (!_loading && _err != null) TrainEmpty(icon: Icons.cloud_off_rounded, text: _err!, action: TextButton(onPressed: _load, child: Text(app.tr('Try again', 'மீண்டும் முயற்சி')))),
                if (!_loading && _err == null && _rows.isEmpty)
                  TrainEmpty(icon: Icons.history_edu_rounded, text: app.tr('You have not added any train yet.', 'நீங்கள் இன்னும் ரயில் எதுவும் சேர்க்கவில்லை.')),
                for (final t in _rows)
                  TrainCard(
                    t: t,
                    onTap: () => openTrain(context, tInt(t['trainId'])),
                    middle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tS(t['originEn']).isEmpty ? app.tr('No stops yet', 'நிறுத்தங்கள் இல்லை') : '${tT(t, 'originEn', 'originTa')}  →  ${tT(t, 'destEn', 'destTa')}', style: tts(14, weight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(app.tr('${tInt(t['stopCount']) ?? 0} stops', '${tInt(t['stopCount']) ?? 0} நிறுத்தங்கள்'), style: tts(12, color: kNxMuted)),
                      const SizedBox(height: 8),
                      Row(children: [
                        OutlinedButton.icon(
                          onPressed: () async {
                            final saved = await openAddTrain(context, trainId: tInt(t['trainId']));
                            if (saved) {
                              trainRepo.load(force: true);
                              _load();
                            }
                          },
                          icon: const Icon(Icons.edit_rounded, size: 17),
                          label: Text(app.tr('Edit', 'மாற்று')),
                        ),
                        const SizedBox(width: 8),
                        TextButton.icon(onPressed: () => _delete(t), icon: const Icon(Icons.delete_outline_rounded, size: 18, color: kRed), label: Text(app.tr('Remove', 'நீக்கு'), style: tts(14, weight: FontWeight.w700, color: kRed))),
                      ]),
                    ]),
                  ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
