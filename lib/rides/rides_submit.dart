import 'package:flutter/material.dart';

import '../app_state.dart';
import '../auth/auth_guard.dart';
import '../bus/bus_api.dart';
import '../new_header.dart';
import '../theme.dart';

/// Local Rides: any registered user can add a driver / carrier number. It is saved as "waiting" and shows to everybody after an admin approves it.

const Color _kRed = Color(0xFFB3261E);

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

  InputDecoration _dec({String? hint}) => InputDecoration(
        hintText: hint,
        hintStyle: ts(15, color: kNxMuted),
        filled: true,
        fillColor: Colors.white,
        counterText: '',
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: kNxBorder, width: 1.4)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: kNxNavy, width: 1.6)),
      );

  Widget _field(TextEditingController c, String label, {String? hint, TextInputType? type, int max = 100}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.fromLTRB(2, 14, 0, 8), child: Text(label, style: ts(16, weight: FontWeight.w700, color: kNxInk))),
      TextField(controller: c, keyboardType: type, maxLength: max, style: ts(16, color: kNxInk), decoration: _dec(hint: hint)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    Widget catChip(String id, IconData icon, String label) {
      final on = _cat == id;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _cat = id),
          child: Container(
            margin: EdgeInsets.only(right: id == 'tricycle' ? 0 : 10),
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
            decoration: BoxDecoration(
              color: on ? kNxSoft : Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: on ? kNxNavy : kNxBorder, width: on ? 1.8 : 1.4),
            ),
            child: Column(children: [
              Icon(icon, color: kNxNavy, size: 30),
              const SizedBox(height: 6),
              Text(label, maxLines: 2, textAlign: TextAlign.center, style: ts(14, weight: FontWeight.w700, color: kNxInk, height: 1.15)),
            ]),
          ),
        ),
      );
    }

    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => Scaffold(
        backgroundColor: kNxBg,
        body: Column(children: [
          const NxTopBar(),
          Expanded(
            child: ListView(padding: const EdgeInsets.only(bottom: 30), children: [
              NxHero(
                eyebrow: app.tr('Our town', 'நமது ஊர்'),
                title: _id == null ? app.tr('Add your number', 'எண்ணைச் சேர்க்க') : app.tr('Change your number', 'எண்ணை மாற்ற'),
                subtitle: app.tr('Drivers and carriers of our town.', 'நம் ஊர் ஓட்டுநர்கள் மற்றும் வண்டிகள்.'),
                place: app.tr('Aruppukottai', 'அருப்புக்கோட்டை'),
                asset: 'rides',
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(color: const Color(0xFFFBF3E4), borderRadius: BorderRadius.circular(24), border: Border.all(color: const Color(0xFFF0E2C6))),
                    child: Text(
                      app.tr('Your number is checked by our team and shows to everybody after approval.', 'உங்கள் எண் எங்கள் குழுவால் சரிபார்க்கப்பட்டு, அனுமதிக்குப் பிறகு அனைவருக்கும் தெரியும்.'),
                      style: ts(15, color: const Color(0xFF6B4F1D), height: 1.4),
                    ),
                  ),
                  NxSectionHead(app.tr('Vehicle type', 'வாகன வகை')),
                  Row(children: [
                    catChip('auto', Icons.electric_rickshaw_rounded, app.tr('Auto', 'ஆட்டோ')),
                    catChip('load', Icons.local_shipping_rounded, app.tr('Load Auto', 'லோடு ஆட்டோ')),
                    catChip('tricycle', Icons.pedal_bike_rounded, app.tr('Tri Cycle', 'முச்சக்கர வண்டி')),
                  ]),
                  if (_cat == 'auto' && widget.stands.isNotEmpty) ...[
                    Padding(padding: const EdgeInsets.fromLTRB(2, 18, 0, 8), child: Text(app.tr('Auto stand (if any)', 'ஆட்டோ ஸ்டாண்ட் (இருந்தால்)'), style: ts(16, weight: FontWeight.w700, color: kNxInk))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: kNxBorder, width: 1.4)),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int?>(
                          value: _standId,
                          isExpanded: true,
                          iconEnabledColor: kNxNavy,
                          items: [
                            DropdownMenuItem<int?>(value: null, child: Text(app.tr('No stand (individual auto)', 'ஸ்டாண்ட் இல்லை (தனிப்பட்ட ஆட்டோ)'), style: ts(16, color: kNxInk))),
                            for (final s in widget.stands)
                              DropdownMenuItem<int?>(
                                value: _int(s['standId']),
                                child: Text(app.lang == 'ta' && _s(s['nameTa']).isNotEmpty ? _s(s['nameTa']) : _s(s['nameEn']), overflow: TextOverflow.ellipsis, style: ts(16, color: kNxInk)),
                              ),
                          ],
                          onChanged: (v) => setState(() => _standId = v),
                        ),
                      ),
                    ),
                  ],
                  NxSectionHead(app.tr('Details', 'விவரங்கள்')),
                  _field(_nameEn, app.tr('Name (English) *', 'பெயர் (ஆங்கிலம்) *'), max: 80),
                  _field(_nameTa, app.tr('Name (Tamil)', 'பெயர் (தமிழ்)'), max: 100),
                  _field(_phone, app.tr('Mobile number *', 'மொபைல் எண் *'), hint: '98421 11201', type: TextInputType.phone, max: 15),
                  _field(_vehicle, app.tr('Vehicle number', 'வாகன எண்'), hint: 'TN 67 AA 4128', max: 30),
                  _field(_address, app.tr('Street / address', 'தெரு / முகவரி'), max: 200),
                  _field(_area, app.tr('Areas you serve', 'நீங்கள் சேவை செய்யும் பகுதிகள்'), hint: 'Gandhi Nagar, Bus Stand', max: 120),
                  _field(_note, _cat == 'auto' ? app.tr('Note (timings, trips...)', 'குறிப்பு (நேரம், பயணம்...)') : app.tr('What it carries / capacity', 'என்ன ஏற்றுவீர்கள் / எடை'), hint: _cat == 'auto' ? '' : 'Up to 750 kg', max: 160),
                  const SizedBox(height: 22),
                  Material(
                    color: Colors.transparent,
                    child: Ink(
                      height: 60,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        gradient: const LinearGradient(colors: [Color(0xFF2B7BAE), Color(0xFF1B4F80)]),
                        boxShadow: const [BoxShadow(color: Color(0x401D5282), blurRadius: 12, offset: Offset(0, 5))],
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(24),
                        onTap: _saving ? null : _send,
                        child: Center(
                          child: _saving
                              ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.6, color: Colors.white))
                              : Text(app.tr('Send for approval', 'அனுமதிக்கு அனுப்பு'), style: ts(19, weight: FontWeight.w800, color: Colors.white)),
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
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
          TextButton(onPressed: () => Navigator.pop(dc, true), child: Text(app.tr('Remove', 'நீக்கு'), style: const TextStyle(color: _kRed))),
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
    Widget msg(String t, {bool err = false}) => Padding(padding: const EdgeInsets.fromLTRB(20, 50, 20, 0), child: Text(t, textAlign: TextAlign.center, style: ts(16, color: err ? _kRed : kNxMuted)));
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => Scaffold(
        backgroundColor: kNxBg,
        body: Column(children: [
          const NxTopBar(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
                children: [
                  NxSectionHead(app.tr('My numbers', 'எனது எண்கள்'), size: 22, padding: const EdgeInsets.fromLTRB(0, 8, 0, 14)),
                  if (_loading)
                    const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: CircularProgressIndicator()))
                  else if (_err != null && _rows.isEmpty)
                    msg(_err!, err: true)
                  else if (_rows.isEmpty)
                    msg(app.tr('You have not added any number yet.', 'நீங்கள் இன்னும் எண் எதுவும் சேர்க்கவில்லை.'))
                  else
                    for (final r in _rows) _card(r),
                ],
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _card(Map<String, dynamic> r) {
    final st = _s(r['status']);
    final Color c = st == 'Approved' ? const Color(0xFF1B7A3A) : (st == 'Rejected' ? _kRed : kNxGoldDark);
    final Color bg = st == 'Approved' ? const Color(0xFFE6F6EA) : (st == 'Rejected' ? const Color(0xFFFDE8E8) : const Color(0xFFFBF3E4));
    final label = st == 'Approved' ? app.tr('Approved', 'அனுமதிக்கப்பட்டது') : (st == 'Rejected' ? app.tr('Not added', 'சேர்க்கப்படவில்லை') : app.tr('Waiting for approval', 'அனுமதிக்காக காத்திருக்கிறது'));
    final cat = _s(r['category']) == 'load' ? app.tr('Load Auto', 'லோடு ஆட்டோ') : (_s(r['category']) == 'tricycle' ? app.tr('Tri Cycle', 'முச்சக்கர வண்டி') : app.tr('Auto', 'ஆட்டோ'));
    final note = _s(r['reviewNote']);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26), border: Border.all(color: kNxBorder, width: 1.4)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_s(r['nameEn']), style: ts(17, weight: FontWeight.w800, color: kNxInk)),
        const SizedBox(height: 4),
        Text('$cat • ${_s(r['phone'])}${_s(r['vehicleNo']).isEmpty ? '' : ' • ${_s(r['vehicleNo'])}'}', style: ts(14, color: kNxMuted)),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
            child: Text(label, style: ts(12.5, weight: FontWeight.w800, color: c)),
          ),
        ),
        if (st == 'Rejected' && note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${app.tr('Reason', 'காரணம்')}: $note', style: ts(13.5, color: _kRed))),
        const SizedBox(height: 6),
        Row(children: [
          TextButton.icon(onPressed: () => _edit(r), icon: const Icon(Icons.edit_outlined, size: 18, color: kNxNavy), label: Text(app.tr('Change', 'மாற்று'), style: ts(14.5, weight: FontWeight.w700, color: kNxNavy))),
          TextButton.icon(onPressed: () => _delete(r), icon: const Icon(Icons.delete_outline_rounded, size: 18, color: _kRed), label: Text(app.tr('Remove', 'நீக்கு'), style: ts(14.5, weight: FontWeight.w700, color: _kRed))),
        ]),
      ]),
    );
  }
}
