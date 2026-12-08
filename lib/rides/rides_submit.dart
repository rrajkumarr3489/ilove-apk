import 'package:flutter/material.dart';

import '../app_state.dart';
import '../auth/auth_guard.dart';
import '../bus/bus_api.dart';
import '../theme.dart' hide ts;
import '../theme.dart' as th show ts;

/// Same font rule as Bus Timings: 2 pt smaller in Tamil, and a little lighter weight.
TextStyle _ts(double size, {FontWeight weight = FontWeight.w500, Color color = kInk, double? height}) =>
    th.ts(app.lang == 'ta' ? size - 2 : size, weight: weight == FontWeight.w800 ? FontWeight.w700 : weight, color: color, height: height);

/// Local Rides: any registered user can add a driver / carrier number. It is saved as "waiting" and shows to everybody after an admin approves it.

String _s(dynamic v) => (v ?? '').toString();
int? _int(dynamic v) => v is num ? v.toInt() : int.tryParse(_s(v));

/// Opens the "add a number" page. Guests are asked to register first. Returns true when something was sent.
Future<bool> openAddRide(BuildContext context, List<Map<String, dynamic>> stands, {Map<String, dynamic>? existing}) async {
  final ok = await requireLogin(
    context,
    whyEn: 'To add a number you must be registered, so we know who sent it. You can still search and call as a guest.',
    whyTa: 'எண்ணைச் சேர்க்க நீங்கள் பதிவு செய்திருக்க வேண்டும் - யார் அனுப்பினார்கள் என்பது தெரிய வேண்டும். விருந்தினராக தேடலாம், அழைக்கலாம்.',
  );
  if (!ok || !context.mounted) return false;
  final sent = await Navigator.push<bool>(context, MaterialPageRoute<bool>(builder: (_) => AddRideScreen(stands: stands, existing: existing)));
  return sent == true;
}

Future<void> openMyRides(BuildContext context, List<Map<String, dynamic>> stands) async {
  final ok = await requireLogin(
    context,
    whyEn: 'Please log in to see the numbers you added.',
    whyTa: 'நீங்கள் சேர்த்த எண்களைப் பார்க்க உள்நுழையுங்கள்.',
  );
  if (!ok || !context.mounted) return;
  await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => MyRidesScreen(stands: stands)));
}

class AddRideScreen extends StatefulWidget {
  final List<Map<String, dynamic>> stands;
  final Map<String, dynamic>? existing;

  const AddRideScreen({super.key, required this.stands, this.existing});

  @override
  State<AddRideScreen> createState() => _AddRideScreenState();
}

class _AddRideScreenState extends State<AddRideScreen> {
  final _nameEn = TextEditingController();
  final _nameTa = TextEditingController();
  final _phone = TextEditingController();
  final _vehicle = TextEditingController();
  final _address = TextEditingController();
  final _area = TextEditingController();
  final _note = TextEditingController();
  String _cat = 'auto';
  int? _standId;
  bool _saving = false;

  int? get _id => widget.existing == null ? null : _int(widget.existing!['contactId']);

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _cat = _s(e['category']).isEmpty ? 'auto' : _s(e['category']);
      _standId = _int(e['standId']);
      _nameEn.text = _s(e['nameEn']);
      _nameTa.text = _s(e['nameTa']);
      _phone.text = _s(e['phone']).replaceFirst('+91', '');
      _vehicle.text = _s(e['vehicleNo']);
      _address.text = _s(e['addressEn']);
      _area.text = _s(e['areaTagEn']);
      _note.text = _s(e['noteEn']);
    }
  }

  @override
  void dispose() {
    for (final c in [_nameEn, _nameTa, _phone, _vehicle, _address, _area, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  void _msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _send() async {
    if (_nameEn.text.trim().isEmpty && _nameTa.text.trim().isEmpty) {
      _msg(app.tr('Enter the name.', 'பெயரை உள்ளிடுங்கள்.'));
      return;
    }
    final digits = _phone.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 10) {
      _msg(app.tr('Enter a valid 10 digit mobile number.', 'சரியான 10 இலக்க மொபைல் எண்ணை உள்ளிடுங்கள்.'));
      return;
    }
    setState(() => _saving = true);
    try {
      final body = <String, dynamic>{
        'category': _cat,
        'standId': _cat == 'auto' ? _standId : null,
        // the English name is required by the server: use the Tamil one when only that is typed
        'nameEn': _nameEn.text.trim().isEmpty ? _nameTa.text.trim() : _nameEn.text.trim(),
        'nameTa': _nameTa.text.trim(),
        'vehicleNo': _vehicle.text.trim(),
        'addressEn': _address.text.trim(),
        'areaTagEn': _area.text.trim(),
        'noteEn': _note.text.trim(),
        'phone': digits,
      };
      if (_id == null) {
        await BusApi.post('/rides/mine', body);
      } else {
        await BusApi.post('/rides/mine/$_id', body);
      }
      if (!mounted) return;
      _msg(app.tr('Sent! It will show in the app after approval.', 'அனுப்பப்பட்டது! அனுமதிக்குப் பிறகு ஆப்பில் தெரியும்.'));
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _msg(BusApi.friendly(e));
      }
    }
  }

  Widget _field(TextEditingController c, String label, {String? hint, TextInputType? type, int max = 100}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        keyboardType: type,
        maxLength: max,
        decoration: InputDecoration(labelText: label, hintText: hint, counterText: '', border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)), isDense: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pc = Theme.of(context).colorScheme.primary;
    Widget catChip(String id, IconData icon, String label) {
      final on = _cat == id;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _cat = id),
          child: Container(
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(color: on ? pc : Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: on ? pc : kLine)),
            child: Column(children: [
              Icon(icon, color: on ? Colors.white : pc),
              const SizedBox(height: 4),
              Text(label, textAlign: TextAlign.center, style: _ts(11.5, weight: FontWeight.w800, color: on ? Colors.white : kInk)),
            ]),
          ),
        ),
      );
    }

    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: Text(_id == null ? app.tr('Add your number', 'உங்கள் எண்ணைச் சேர்க்க') : app.tr('Change your number', 'எண்ணை மாற்ற'), style: _ts(16, weight: FontWeight.w800))),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(color: pc.withAlpha(24), borderRadius: BorderRadius.circular(14)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.verified_user_outlined, size: 18, color: pc),
              const SizedBox(width: 8),
              Expanded(child: Text(app.tr('Your number is checked by our team and shows to everybody after approval.', 'உங்கள் எண் எங்கள் குழுவால் சரிபார்க்கப்பட்டு, அனுமதிக்குப் பிறகு அனைவருக்கும் தெரியும்.'), style: _ts(12, color: kInk, height: 1.4))),
            ]),
          ),
          Text(app.tr('Vehicle type', 'வாகன வகை'), style: _ts(12.5, weight: FontWeight.w800, color: kMuted)),
          const SizedBox(height: 6),
          Row(children: [
            catChip('auto', Icons.electric_rickshaw_rounded, app.tr('Auto', 'ஆட்டோ')),
            catChip('load', Icons.local_shipping_rounded, app.tr('Load Auto', 'லோடு ஆட்டோ')),
            catChip('tricycle', Icons.pedal_bike_rounded, app.tr('Tri Cycle', 'முச்சக்கர வண்டி')),
          ]),
          const SizedBox(height: 14),
          if (_cat == 'auto' && widget.stands.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<int?>(
                value: _standId,
                isExpanded: true,
                decoration: InputDecoration(labelText: app.tr('Auto stand (if any)', 'ஆட்டோ ஸ்டாண்ட் (இருந்தால்)'), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)), isDense: true),
                items: [
                  DropdownMenuItem<int?>(value: null, child: Text(app.tr('No stand (individual auto)', 'ஸ்டாண்ட் இல்லை (தனிப்பட்ட ஆட்டோ)'))),
                  for (final s in widget.stands)
                    DropdownMenuItem<int?>(value: _int(s['standId']), child: Text(app.lang == 'ta' && _s(s['nameTa']).isNotEmpty ? _s(s['nameTa']) : _s(s['nameEn']), overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() => _standId = v),
              ),
            ),
          _field(_nameEn, app.tr('Name (English) *', 'பெயர் (ஆங்கிலம்) *'), max: 80),
          _field(_nameTa, app.tr('Name (Tamil)', 'பெயர் (தமிழ்)'), max: 100),
          _field(_phone, app.tr('Mobile number *', 'மொபைல் எண் *'), hint: '98421 11201', type: TextInputType.phone, max: 15),
          _field(_vehicle, app.tr('Vehicle number', 'வாகன எண்'), hint: 'TN 67 AA 4128', max: 30),
          _field(_address, app.tr('Street / address', 'தெரு / முகவரி'), max: 200),
          _field(_area, app.tr('Areas you serve', 'நீங்கள் சேவை செய்யும் பகுதிகள்'), hint: 'Gandhi Nagar, Bus Stand', max: 120),
          _field(_note, _cat == 'auto' ? app.tr('Note (timings, trips...)', 'குறிப்பு (நேரம், பயணம்...)') : app.tr('What it carries / capacity', 'என்ன ஏற்றுவீர்கள் / எடை'), hint: _cat == 'auto' ? '' : 'Up to 750 kg', max: 160),
          const SizedBox(height: 4),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _saving ? null : _send,
              style: ElevatedButton.styleFrom(backgroundColor: pc, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              child: _saving
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(app.tr('Send for approval', 'அனுமதிக்கு அனுப்பு'), style: _ts(14.5, weight: FontWeight.w800, color: Colors.white)),
            ),
          ),
          const SizedBox(height: 20),
        ]),
      ),
    );
  }
}

/// The numbers I added, with their status (waiting / approved / not added).
class MyRidesScreen extends StatefulWidget {
  final List<Map<String, dynamic>> stands;

  const MyRidesScreen({super.key, required this.stands});

  @override
  State<MyRidesScreen> createState() => _MyRidesScreenState();
}

class _MyRidesScreenState extends State<MyRidesScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String? _err;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await BusApi.get('/rides/mine') as List<dynamic>;
      if (!mounted) return;
      setState(() {
        _rows = [for (final x in r) if (x is Map) Map<String, dynamic>.from(x)];
        _loading = false;
        _err = null;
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

  Future<void> _delete(Map<String, dynamic> r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => AlertDialog(
        title: Text(app.tr('Remove this number?', 'இந்த எண்ணை நீக்கவா?')),
        content: Text(_s(r['nameEn'])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(app.tr('No', 'வேண்டாம்'))),
          TextButton(onPressed: () => Navigator.pop(dc, true), child: Text(app.tr('Remove', 'நீக்கு'), style: const TextStyle(color: kRed))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await BusApi.post('/rides/mine/${r['contactId']}/delete', <String, dynamic>{});
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(BusApi.friendly(e))));
    }
  }

  Future<void> _edit(Map<String, dynamic> r) async {
    final sent = await Navigator.push<bool>(context, MaterialPageRoute<bool>(builder: (_) => AddRideScreen(stands: widget.stands, existing: r)));
    if (sent == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: Text(app.tr('My numbers', 'என் எண்கள்'), style: _ts(16, weight: FontWeight.w800))),
        body: RefreshIndicator(
          onRefresh: _load,
          child: _loading
              ? ListView(children: const [SizedBox(height: 200), Center(child: CircularProgressIndicator())])
              : (_err != null && _rows.isEmpty)
                  ? ListView(padding: const EdgeInsets.all(30), children: [const SizedBox(height: 100), Text(_err!, textAlign: TextAlign.center, style: _ts(13, color: kRed))])
                  : _rows.isEmpty
                      ? ListView(padding: const EdgeInsets.all(30), children: [const SizedBox(height: 100), Text(app.tr('You have not added any number yet.', 'நீங்கள் இன்னும் எண் எதுவும் சேர்க்கவில்லை.'), textAlign: TextAlign.center, style: _ts(13, color: kMuted))])
                      : ListView(padding: const EdgeInsets.all(16), children: [for (final r in _rows) _card(r)]),
        ),
      ),
    );
  }

  Widget _card(Map<String, dynamic> r) {
    final st = _s(r['status']);
    final Color c = st == 'Approved' ? const Color(0xFF188038) : (st == 'Rejected' ? kRed : const Color(0xFFB45309));
    final label = st == 'Approved' ? app.tr('Approved', 'அனுமதிக்கப்பட்டது') : (st == 'Rejected' ? app.tr('Not added', 'சேர்க்கப்படவில்லை') : app.tr('Waiting for approval', 'அனுமதிக்காக காத்திருக்கிறது'));
    final cat = _s(r['category']) == 'load' ? app.tr('Load Auto', 'லோடு ஆட்டோ') : (_s(r['category']) == 'tricycle' ? app.tr('Tri Cycle', 'முச்சக்கர வண்டி') : app.tr('Auto', 'ஆட்டோ'));
    final note = _s(r['reviewNote']);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kLine)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(_s(r['nameEn']), style: _ts(14, weight: FontWeight.w800))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: c.withAlpha(26), borderRadius: BorderRadius.circular(8)),
            child: Text(label, style: _ts(10.5, weight: FontWeight.w800, color: c)),
          ),
        ]),
        const SizedBox(height: 4),
        Text('$cat • ${_s(r['phone'])}${_s(r['vehicleNo']).isEmpty ? '' : ' • ${_s(r['vehicleNo'])}'}', style: _ts(12, color: kMuted)),
        if (st == 'Rejected' && note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${app.tr('Reason', 'காரணம்')}: $note', style: _ts(11.5, color: kRed))),
        const SizedBox(height: 8),
        Row(children: [
          TextButton.icon(onPressed: () => _edit(r), icon: const Icon(Icons.edit_rounded, size: 16), label: Text(app.tr('Change', 'மாற்று'))),
          TextButton.icon(onPressed: () => _delete(r), icon: const Icon(Icons.delete_outline_rounded, size: 16, color: kRed), label: Text(app.tr('Remove', 'நீக்கு'), style: const TextStyle(color: kRed))),
        ]),
      ]),
    );
  }
}
