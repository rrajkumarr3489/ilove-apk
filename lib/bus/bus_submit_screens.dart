import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../auth/auth_guard.dart';
import '../auth/auth_service.dart';
import '../theme.dart';
import 'bus_api.dart';
import 'bus_models.dart';
import 'bus_repo.dart';
import '../new_header.dart';
import 'bus_widgets.dart';
import 'place_picker_screen.dart';

/// Entry points. Both ask a guest to register first; if the guest cancels, nothing opens.
Future<void> openAddBus(BuildContext context) async {
  final ok = await requireLogin(context);
  if (!ok || !context.mounted) return;
  await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const AddBusScreen()));
}

Future<void> openAddTiming(BuildContext context, int routeId) async {
  final ok = await requireLogin(context,
      whyEn: 'To add a timing for this bus you must be registered, so we know who added it. '
          'You can still view all bus timings as a guest.',
      whyTa: 'இந்த பேருந்துக்கு நேரம் சேர்க்க நீங்கள் பதிவு செய்திருக்க வேண்டும் - யார் சேர்த்தார்கள் என்பது தெரிய வேண்டும். '
          'விருந்தினராக அனைத்து பேருந்து நேரங்களையும் பார்க்கலாம்.');
  if (!ok || !context.mounted) return;
  await Navigator.push(
      context, MaterialPageRoute<void>(builder: (_) => AddTimingScreen(routeId: routeId)));
}

Future<void> openMyEntries(BuildContext context) async {
  final ok = await requireLogin(context,
      whyEn: 'Login to see the bus details you have sent.',
      whyTa: 'நீங்கள் அனுப்பிய பேருந்து விவரங்களைப் பார்க்க உள்நுழையுங்கள்.');
  if (!ok || !context.mounted) return;
  await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const MySubmissionsScreen()));
}

// ------------------------------------------------------------------ helpers

String _two(int n) => n.toString().padLeft(2, '0');
String _hhmm(int m) => '${_two(m ~/ 60)}:${_two(m % 60)}';

const List<String> _dEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const List<String> _dTa = ['திங்', 'செவ்', 'புத', 'வியா', 'வெள்', 'சனி', 'ஞாயி'];

String daysLabel(int mask) {
  if (mask == 127) return app.tr('Every day', 'தினமும்');
  if (mask == 31) return app.tr('Mon-Fri', 'திங்-வெள்');
  final names = <String>[];
  for (var i = 0; i < 7; i++) {
    if ((mask & (1 << i)) != 0) names.add(app.lang == 'ta' ? _dTa[i] : _dEn[i]);
  }
  return names.join(', ');
}

class TripDraft {
  int minutes;
  int mask;
  TripDraft(this.minutes, this.mask);
}

/// Days of the week as chips. Used for new timings and when editing one.
class DaysPicker extends StatelessWidget {
  final int mask;
  final ValueChanged<int> onChanged;

  const DaysPicker({super.key, required this.mask, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < 7; i++)
          GestureDetector(
            onTap: () {
              final on = (mask & (1 << i)) != 0;
              onChanged(on ? (mask & ~(1 << i)) : (mask | (1 << i)));
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              decoration: BoxDecoration(
                color: (mask & (1 << i)) != 0 ? kNxSoft : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: (mask & (1 << i)) != 0 ? kNxNavy.withAlpha(90) : kNxBorder, width: 1.5),
              ),
              child: Text(app.lang == 'ta' ? _dTa[i] : _dEn[i], style: ts(14, weight: (mask & (1 << i)) != 0 ? FontWeight.w800 : FontWeight.w600, color: kNxNavy)),
            ),
          ),
      ],
    );
  }
}

/// List of departure times (from the starting place) with their running days.
class TripsEditor extends StatefulWidget {
  final List<TripDraft> trips;
  final VoidCallback onChanged;

  const TripsEditor({super.key, required this.trips, required this.onChanged});

  @override
  State<TripsEditor> createState() => _TripsEditorState();
}

class _TripsEditorState extends State<TripsEditor> {
  int _mask = 127;

  Future<void> _add() async {
    final t = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 6, minute: 0),
      helpText: app.tr('Departure time', 'புறப்படும் நேரம்'),
    );
    if (t == null) return;
    final m = t.hour * 60 + t.minute;
    if (_mask == 0) {
      if (mounted) showMsg(context, app.tr('Choose at least one day.', 'குறைந்தது ஒரு நாளைத் தேர்வு செய்யுங்கள்.'));
      return;
    }
    if (widget.trips.any((e) => e.minutes == m && e.mask == _mask)) {
      if (mounted) showMsg(context, app.tr('That time is already added.', 'அந்த நேரம் ஏற்கனவே சேர்க்கப்பட்டுள்ளது.'));
      return;
    }
    widget.trips.add(TripDraft(m, _mask));
    widget.trips.sort((a, b) => a.minutes.compareTo(b.minutes));
    widget.onChanged();
    setState(() {});
  }

  Future<void> _editDays(TripDraft t) async {
    var m = t.mask;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text('${_hhmm(t.minutes)} - ${app.tr('runs on', 'ஓடும் நாட்கள்')}'),
          content: DaysPicker(mask: m, onChanged: (v) => setD(() => m = v)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(app.tr('Cancel', 'ரத்து'))),
            FilledButton(
              onPressed: m == 0 ? null : () => Navigator.pop(ctx, true),
              child: Text(app.tr('OK', 'சரி')),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      t.mask = m;
      widget.onChanged();
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(app.tr('Runs on (for the time you add next)', 'ஓடும் நாட்கள் (அடுத்து சேர்க்கும் நேரத்திற்கு)'), style: ts(bs(14), color: kNxMuted)),
        const SizedBox(height: 8),
        DaysPicker(mask: _mask, onChanged: (v) => setState(() => _mask = v)),
        const SizedBox(height: 12),
        if (widget.trips.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(app.tr('No time added yet.', 'இன்னும் நேரம் சேர்க்கவில்லை.'), style: ts(bs(15), color: kNxMuted)),
          ),
        for (final t in widget.trips)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: kNxBorder, width: 1.5)),
            child: InkWell(
              onTap: () => _editDays(t),
              child: Row(
                children: [
                  const Icon(Icons.schedule_rounded, color: kNxNavy, size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(fmtClock(t.minutes), style: ts(20, weight: FontWeight.w800, color: kNxInk)),
                        Text(daysLabel(t.mask), style: ts(bs(14), color: kNxMuted)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: kRed),
                    onPressed: () {
                      widget.trips.remove(t);
                      widget.onChanged();
                      setState(() {});
                    },
                  ),
                ],
              ),
            ),
          ),
        Align(alignment: Alignment.centerLeft, child: NxChip(app.tr('Add departure time', 'நேரம் சேர்க்க'), selected: false, onTap: _add)),
      ],
    );
  }
}

List<Map<String, dynamic>> _tripsJson(List<TripDraft> trips) => [
      for (final t in trips) <String, dynamic>{'departTime': _hhmm(t.minutes), 'daysMask': t.mask},
    ];

/// Sends the entry. Returns true when it was saved.
Future<bool> _send(BuildContext context, Map<String, dynamic> body) async {
  try {
    body['deviceId'] = app.deviceId;
    await BusApi.post('/bus/submissions', body);
    return true;
  } on ApiException catch (e) {
    if (e.status == 401) {
      await auth.expire();
      if (context.mounted) {
        showMsg(context, app.tr('Your login has expired. Please login again and press Send.',
            'உங்கள் உள்நுழைவு காலாவதியானது. மீண்டும் உள்நுழைந்து அனுப்பவும்.'));
        await requireLogin(context);
      }
      return false;
    }
    if (context.mounted) showMsg(context, e.message);
    return false;
  } catch (e) {
    if (context.mounted) showMsg(context, BusApi.friendly(e));
    return false;
  }
}

Future<void> _thanks(BuildContext context) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.check_circle_rounded, color: kGreen, size: 36),
      title: Text(app.tr('Thank you!', 'நன்றி!')),
      content: Text(
        app.tr(
          'Your bus details were added and are now live in the app. '
              'You can see them in "My entries".',
          'உங்கள் விவரங்கள் சேர்க்கப்பட்டன. இப்போது ஆப்பில் தெரியும். '
              '"என் பதிவுகள்" பகுதியில் பார்க்கலாம்.',
        ),
        style: ts(14.5, height: 1.4),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(app.tr('OK', 'சரி')))],
    ),
  );
}

/// Round white input. The name of the field is written above it with [_f].
InputDecoration _dec(String label, {String? hint, IconData? icon}) => InputDecoration(
      hintText: hint,
      hintStyle: ts(16, color: kMuted),
      suffixIcon: icon == null ? null : Icon(icon, size: 26, color: kNxInk),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: const BorderSide(color: kNxBorder, width: 1.5)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: const BorderSide(color: kNxBorder, width: 1.5)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: const BorderSide(color: kNxNavy, width: 1.5)),
    );

/// A field with its name above it.
Widget _f(String label, Widget field) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(label, style: ts(bs(17), weight: FontWeight.w700, color: kNxInk))),
          field,
        ],
      ),
    );

Widget _bar(Widget hero, List<Widget> children) => Column(
      children: [
        const NxTopBar(),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 30),
            children: [
              hero,
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
              ),
            ],
          ),
        ),
      ],
    );

// ------------------------------------------------------------------ new bus

class _ViaDraft {
  Place? place;
  final TextEditingController minutes = TextEditingController();
}

class AddBusScreen extends StatefulWidget {
  const AddBusScreen({super.key});

  @override
  State<AddBusScreen> createState() => _AddBusScreenState();
}

class _AddBusScreenState extends State<AddBusScreen> {
  Place? _from;
  Place? _to;
  int? _typeId;
  final _routeNo = TextEditingController();
  final _hours = TextEditingController();
  final _mins = TextEditingController();
  final _fare = TextEditingController();
  final _note = TextEditingController();
  final List<_ViaDraft> _via = [];
  final List<TripDraft> _trips = [];
  bool _busy = false;

  @override
  void dispose() {
    _routeNo.dispose();
    _hours.dispose();
    _mins.dispose();
    _fare.dispose();
    _note.dispose();
    for (final v in _via) {
      v.minutes.dispose();
    }
    super.dispose();
  }

  Future<Place?> _pick(String title) => Navigator.push<Place>(
      context, MaterialPageRoute<Place>(builder: (_) => PlacePickerScreen(title: title, allPlaces: true)));

  int get _duration => (int.tryParse(_hours.text.trim()) ?? 0) * 60 + (int.tryParse(_mins.text.trim()) ?? 0);

  String? _check() {
    if (_from == null) return app.tr('Choose the From place.', 'புறப்படும் இடத்தைத் தேர்வு செய்யுங்கள்.');
    if (_to == null) return app.tr('Choose the To place.', 'சேரும் இடத்தைத் தேர்வு செய்யுங்கள்.');
    if (_from!.id == _to!.id) return app.tr('From and To cannot be the same.', 'புறப்படும் இடமும் சேரும் இடமும் ஒன்றாக இருக்கக்கூடாது.');
    final d = _duration;
    if (d < 1) return app.tr('Enter the journey time (hours and minutes).', 'பயண நேரத்தை (மணி, நிமிடம்) உள்ளிடவும்.');
    if (d > 2000) return app.tr('Journey time is too long.', 'பயண நேரம் மிக அதிகமாக உள்ளது.');
    final seen = <int>{};
    var last = 0;
    for (final v in _via) {
      if (v.place == null) return app.tr('Choose a place for every via stop, or remove the empty row.', 'ஒவ்வொரு வழி நிறுத்தத்திற்கும் இடத்தைத் தேர்வு செய்யுங்கள் அல்லது காலி வரிசையை நீக்குங்கள்.');
      final m = int.tryParse(v.minutes.text.trim()) ?? 0;
      if (m < 1 || m >= d) {
        return app.tr('${v.place!.nameEn}: minutes after start must be more than 0 and less than the journey time.',
            '${v.place!.nameTa.isEmpty ? v.place!.nameEn : v.place!.nameTa}: புறப்பட்ட பின் நிமிடங்கள் 0-க்கு மேல், பயண நேரத்திற்குள் இருக்க வேண்டும்.');
      }
      if (m <= last) return app.tr('Via stops must be in travel order with increasing minutes.', 'வழி நிறுத்தங்கள் பயண வரிசையில், நிமிடங்கள் கூடிக்கொண்டே இருக்க வேண்டும்.');
      last = m;
      if (!seen.add(v.place!.id) || v.place!.id == _from!.id || v.place!.id == _to!.id) {
        return app.tr('A place is repeated (or same as From/To).', 'ஓர் இடம் மீண்டும் வருகிறது (அல்லது From/To-வுடன் ஒன்றாக உள்ளது).');
      }
    }
    if (_trips.isEmpty) return app.tr('Add at least one departure time.', 'குறைந்தது ஒரு புறப்படும் நேரத்தைச் சேர்க்கவும்.');
    return null;
  }

  Future<void> _submit() async {
    final problem = _check();
    if (problem != null) {
      showMsg(context, problem);
      return;
    }
    if (!await requireLogin(context)) return; // login may have expired meanwhile
    if (!mounted) return;
    setState(() => _busy = true);
    final fare = double.tryParse(_fare.text.trim());
    final ok = await _send(context, <String, dynamic>{
      'kind': 'NewRoute',
      'fromPlaceId': _from!.id,
      'toPlaceId': _to!.id,
      'busTypeId': _typeId,
      'routeNo': _routeNo.text.trim(),
      'durationMinutes': _duration,
      'fareTotal': fare,
      'note': _note.text.trim(),
      'stops': [
        for (var i = 0; i < _via.length; i++)
          <String, dynamic>{
            'stopSeq': i + 1,
            'placeId': _via[i].place!.id,
            'minutesFromStart': int.parse(_via[i].minutes.text.trim()),
          },
      ],
      'trips': _tripsJson(_trips),
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      await _thanks(context);
      if (mounted) Navigator.pop(context);
    }
  }

  Widget _placeButton(String label, Place? p, VoidCallback onTap, {IconData icon = Icons.search_rounded}) {
    return _f(
      label,
      InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: onTap,
        child: InputDecorator(
          decoration: _dec(label, icon: Icons.search_rounded),
          child: Text(
            p == null ? app.tr('Tap to choose', 'தேர்வு செய்ய தட்டவும்') : p.name(app.lang),
            style: ts(bs(19), weight: p == null ? FontWeight.w400 : FontWeight.w600, color: p == null ? kMuted : kNxInk),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final types = repo.types.values.where((t) => t.active).toList()..sort((a, b) => a.sort.compareTo(b.sort));
    return Scaffold(
      backgroundColor: kNxBg,
      body: _bar(
        NxHero(
          eyebrow: app.tr('Local travel', 'உள்ளூர் பயணம்'),
          title: app.tr('Add a new bus', 'புதிய பேருந்து சேர்க்க'),
          subtitle: app.tr('Added as ${auth.name}. Live straight away.', '${auth.name} பெயரில். உடனே ஆப்பில் தெரியும்.'),
          place: app.tr('Aruppukottai', 'அருப்புக்கோட்டை'),
          asset: 'bus',
        ),
        [
          NxSectionHead(app.tr('Route', 'வழித்தடம்')),
          _placeButton(app.tr('From', 'இருந்து'), _from, () async {
            final p = await _pick(app.tr('From', 'புறப்படும் இடம்'));
            if (p != null) setState(() => _from = p);
          }),
          _placeButton(app.tr('To', 'செல்லும் இடம்'), _to, () async {
            final p = await _pick(app.tr('To', 'சேரும் இடம்'));
            if (p != null) setState(() => _to = p);
          }),
          _f(
            app.tr('Bus type (optional)', 'பேருந்து வகை (விருப்பம்)'),
            DropdownButtonFormField<int>(
              value: _typeId,
              icon: const Icon(Icons.keyboard_arrow_down_rounded, color: kNxInk),
              decoration: _dec(''),
              style: ts(bs(19), weight: FontWeight.w600, color: kNxInk),
              borderRadius: BorderRadius.circular(20),
              items: [
                for (final t in types) DropdownMenuItem<int>(value: t.id, child: Text(t.name(app.lang))),
              ],
              onChanged: (v) => setState(() => _typeId = v),
            ),
          ),
          _f(
            app.tr('Route / bus number (optional)', 'வழித்தட / பேருந்து எண் (விருப்பம்)'),
            TextField(controller: _routeNo, maxLength: 20, style: ts(bs(19), color: kNxInk), decoration: _dec('').copyWith(counterText: '')),
          ),
          NxSectionHead(app.tr('Journey', 'பயணம்')),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _f(
                  app.tr('Hours', 'மணி'),
                  TextField(controller: _hours, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], maxLength: 2, style: ts(bs(19), color: kNxInk), decoration: _dec('').copyWith(counterText: '')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _f(
                  app.tr('Minutes', 'நிமிடம்'),
                  TextField(controller: _mins, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], maxLength: 2, style: ts(bs(19), color: kNxInk), decoration: _dec('').copyWith(counterText: '')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _f(
                  app.tr('Fare ₹', 'கட்டணம் ₹'),
                  TextField(controller: _fare, keyboardType: const TextInputType.numberWithOptions(decimal: true), maxLength: 6, style: ts(bs(19), color: kNxInk), decoration: _dec('').copyWith(counterText: '')),
                ),
              ),
            ],
          ),
          NxSectionHead(app.tr('Via stops (optional)', 'வழி நிறுத்தங்கள்')),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              app.tr('Enter them in travel order. Minutes = time after the bus leaves the From place.', 'பயண வரிசையில் உள்ளிடவும். நிமிடம் = பேருந்து புறப்பட்ட பின் ஆகும் நேரம்.'),
              style: ts(bs(14), color: kNxMuted, height: 1.35),
            ),
          ),
          for (var i = 0; i < _via.length; i++)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 5,
                  child: _placeButton(app.tr('Via ${i + 1}', 'வழி ${i + 1}'), _via[i].place, () async {
                    final p = await _pick(app.tr('Via stop', 'வழி நிறுத்தம்'));
                    if (p != null) setState(() => _via[i].place = p);
                  }),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: _f(
                    app.tr('Min', 'நிமி'),
                    TextField(controller: _via[i].minutes, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], maxLength: 4, style: ts(bs(19), color: kNxInk), decoration: _dec('').copyWith(counterText: '')),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 30),
                  child: IconButton(
                    icon: const Icon(Icons.close_rounded, color: kRed),
                    onPressed: () => setState(() {
                      _via[i].minutes.dispose();
                      _via.removeAt(i);
                    }),
                  ),
                ),
              ],
            ),
          Align(alignment: Alignment.centerLeft, child: NxChip(app.tr('Add via stop', 'நிறுத்தம் சேர்க்க'), selected: false, onTap: () => setState(() => _via.add(_ViaDraft())))),
          NxSectionHead(app.tr('Departure times', 'புறப்படும் நேரங்கள்')),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              app.tr('Time the bus leaves ${_from == null ? 'the From place' : _from!.nameEn}.', 'பேருந்து ${_from == null ? 'புறப்படும் இடத்திலிருந்து' : _from!.name(app.lang)} புறப்படும் நேரம்.'),
              style: ts(bs(14), color: kNxMuted),
            ),
          ),
          TripsEditor(trips: _trips, onChanged: () => setState(() {})),
          NxSectionHead(app.tr('Extra notes', 'கூடுதல் குறிப்புகள்')),
          _f(
            app.tr('Note for our team (optional)', 'குறிப்புகள் (விருப்பம்)'),
            TextField(controller: _note, maxLength: 300, maxLines: 4, style: ts(bs(18), color: kNxInk), decoration: _dec('')),
          ),
          _sendButton(_busy, _submit),
        ],
      ),
    );
  }
}

/// The blue send button (shows a small spinner while sending).
Widget _sendButton(bool busy, VoidCallback onTap) {
  return busy
      ? Container(
          height: 60,
          alignment: Alignment.center,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), gradient: const LinearGradient(colors: [Color(0xFF2B7BAE), Color(0xFF1B4F80)])),
          child: const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white)),
        )
      : NxButton(app.tr('Send', 'அனுப்பு'), icon: Icons.send_rounded, onTap: onTap);
}

// ------------------------------------------------------------------ extra timing

class AddTimingScreen extends StatefulWidget {
  final int routeId;

  const AddTimingScreen({super.key, required this.routeId});

  @override
  State<AddTimingScreen> createState() => _AddTimingScreenState();
}

class _AddTimingScreenState extends State<AddTimingScreen> {
  final List<TripDraft> _trips = [];
  final _note = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_trips.isEmpty) {
      showMsg(context, app.tr('Add at least one departure time.', 'குறைந்தது ஒரு புறப்படும் நேரத்தைச் சேர்க்கவும்.'));
      return;
    }
    final existing = repo.tripsByRoute[widget.routeId] ?? const <Trip>[];
    final fresh = _trips.where((d) => !existing.any((t) => t.departMin == d.minutes && t.mask == d.mask)).toList();
    if (fresh.isEmpty) {
      showMsg(context, app.tr('These timings are already listed for this bus.', 'இந்த நேரங்கள் ஏற்கனவே இந்த பேருந்துக்கு உள்ளன.'));
      return;
    }
    if (!await requireLogin(context)) return;
    if (!mounted) return;
    setState(() => _busy = true);
    final ok = await _send(context, <String, dynamic>{
      'kind': 'AddTiming',
      'busRouteId': widget.routeId,
      'note': _note.text.trim(),
      'trips': _tripsJson(fresh),
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      await _thanks(context);
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = repo.routes[widget.routeId];
    final existing = [...(repo.tripsByRoute[widget.routeId] ?? const <Trip>[])]..sort((a, b) => a.departMin.compareTo(b.departMin));
    return Scaffold(
      backgroundColor: kNxBg,
      body: _bar(
        NxHero(
          eyebrow: app.tr('Local travel', 'உள்ளூர் பயணம்'),
          title: app.tr('Add a timing', 'நேரம் சேர்க்க'),
          subtitle: r == null ? '' : routeTitle(r),
          place: app.tr('Aruppukottai', 'அருப்புக்கோட்டை'),
          asset: 'bus',
        ),
        [
          if (r != null)
            Container(
              margin: const EdgeInsets.only(top: 14),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28), border: Border.all(color: kNxBorder, width: 1.5)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(routeTitle(r), style: ts(bs(21), weight: FontWeight.w800, color: kNxInk)),
                  const SizedBox(height: 4),
                  Text('${typeName(r.typeId)} ${r.routeNo}'.trim(), style: ts(bs(15), color: kNxMuted)),
                  const SizedBox(height: 12),
                  Text(app.tr('Already listed', 'ஏற்கனவே உள்ளவை'), style: ts(bs(14), color: kNxMuted)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [for (final t in existing) Pill(fmtClock(t.departMin), color: kNxNavy)]),
                ],
              ),
            ),
          NxSectionHead(app.tr('New departure times', 'புதிய புறப்படும் நேரங்கள்')),
          TripsEditor(trips: _trips, onChanged: () => setState(() {})),
          NxSectionHead(app.tr('Extra notes', 'கூடுதல் குறிப்புகள்')),
          _f(
            app.tr('Note for our team (optional)', 'குறிப்புகள் (விருப்பம்)'),
            TextField(controller: _note, maxLength: 300, maxLines: 4, style: ts(bs(18), color: kNxInk), decoration: _dec('')),
          ),
          _sendButton(_busy, _submit),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ my entries

class MySubmissionsScreen extends StatefulWidget {
  const MySubmissionsScreen({super.key});

  @override
  State<MySubmissionsScreen> createState() => _MySubmissionsScreenState();
}

class _MySubmissionsScreenState extends State<MySubmissionsScreen> {
  List<Map<String, dynamic>>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _items = null;
    });
    try {
      final r = await BusApi.get('/bus/submissions/mine') as List<dynamic>;
      if (!mounted) return;
      setState(() => _items = [for (final e in r) Map<String, dynamic>.from(e as Map)]);
    } on ApiException catch (e) {
      if (e.status == 401) await auth.expire();
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = BusApi.friendly(e));
    }
  }

  String _place(Map<String, dynamic> m, String key) {
    final ta = jStr(m['${key}Ta']);
    final en = jStr(m['${key}En']);
    return (app.lang == 'ta' && ta.isNotEmpty) ? ta : en;
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> content;
    if (_error != null) {
      content = [
        EmptyState(icon: Icons.cloud_off, title: app.tr('Could not load', 'ஏற்ற முடியவில்லை'), message: _error!),
      ];
    } else if (_items == null) {
      content = const [Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))];
    } else if (_items!.isEmpty) {
      content = [
        EmptyState(
          icon: Icons.inbox_outlined,
          title: app.tr('Nothing sent yet', 'இன்னும் எதுவும் அனுப்பவில்லை'),
          message: app.tr('Bus details you add will be listed here with their status.', 'நீங்கள் சேர்க்கும் பேருந்து விவரங்கள் நிலையுடன் இங்கே தெரியும்.'),
        ),
      ];
    } else {
      content = [
        for (final m in _items!) _entryCard(m),
      ];
    }
    return Scaffold(
      backgroundColor: kNxBg,
      body: Column(
        children: [
          const NxTopBar(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 30),
                children: [
                  NxHero(
                    eyebrow: app.tr('Local travel', 'உள்ளூர் பயணம்'),
                    title: app.tr('My entries', 'என் பதிவுகள்'),
                    subtitle: app.tr('Bus details you sent', 'நீங்கள் அனுப்பிய பேருந்து விவரங்கள்'),
                    place: app.tr('Aruppukottai', 'அருப்புக்கோட்டை'),
                    asset: 'bus',
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: content),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _entryCard(Map<String, dynamic> m) {
    final status = jStr(m['status']);
    final color = status == 'Approved' ? kGreen : (status == 'Rejected' ? kRed : kAmber);
    final label = status == 'Approved'
        ? app.tr('Approved', 'ஏற்கப்பட்டது')
        : (status == 'Rejected' ? app.tr('Rejected', 'நிராகரிக்கப்பட்டது') : app.tr('Waiting for check', 'சரிபார்ப்புக்காக காத்திருக்கிறது'));
    final isNew = jStr(m['kind']) == 'NewRoute';
    final note = jStr(m['reviewNote']);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: kNxBorder, width: 1.5),
        boxShadow: const [BoxShadow(color: Color(0x0F1D5282), blurRadius: 10, offset: Offset(0, 3))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${_place(m, 'from')} → ${_place(m, 'to')}', style: ts(bs(20), weight: FontWeight.w800, color: kNxInk, height: 1.2)),
          const SizedBox(height: 6),
          Text(
            '${isNew ? app.tr('New bus', 'புதிய பேருந்து') : app.tr('Extra timing', 'கூடுதல் நேரம்')} · ${jInt(m['tripCount'])} ${app.tr('timings', 'நேரங்கள்')}',
            style: ts(bs(15), color: kNxMuted),
          ),
          const SizedBox(height: 10),
          Pill(label, color: color),
          if (note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(note, style: ts(bs(14), color: kRed, height: 1.35)),
            ),
        ],
      ),
    );
  }
}
