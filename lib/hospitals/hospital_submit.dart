import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../app_state.dart';
import '../auth/auth_guard.dart';
import '../bus/bus_api.dart';
import '../bus/maps_util.dart';
import '../new_header.dart';
import '../theme.dart';
import 'hospitals_screen.dart';

/// Add a hospital / clinic / lab. It waits for approval (the owners' own entries go live at once).
class HospitalSubmitScreen extends StatefulWidget {
  final Hospital? edit;

  const HospitalSubmitScreen({super.key, this.edit});

  @override
  State<HospitalSubmitScreen> createState() => _HospitalSubmitScreenState();
}

class _HospitalSubmitScreenState extends State<HospitalSubmitScreen> {
  final _nameEn = TextEditingController();
  final _nameTa = TextEditingController();
  final _spEn = TextEditingController();
  final _spTa = TextEditingController();
  final _adEn = TextEditingController();
  final _adTa = TextEditingController();
  final _phone = TextEditingController();
  final _emerg = TextEditingController();
  final _hrEn = TextEditingController();
  final _hrTa = TextEditingController();
  final _noEn = TextEditingController();
  final _noTa = TextEditingController();
  String _kind = 'Private';
  bool _is24 = false, _hasEmerg = false, _hasAmb = false;
  double? _lat, _lng;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final h = widget.edit;
    if (h != null) {
      _nameEn.text = h.nameEn;
      _nameTa.text = h.nameTa;
      _spEn.text = h.specEn;
      _spTa.text = h.specTa;
      _adEn.text = h.addrEn;
      _adTa.text = h.addrTa;
      _phone.text = h.phone;
      _emerg.text = h.emergency;
      _hrEn.text = h.hoursEn;
      _hrTa.text = h.hoursTa;
      _noEn.text = h.noteEn;
      _noTa.text = h.noteTa;
      _kind = h.kind;
      _is24 = h.is24x7;
      _hasEmerg = h.hasEmergency;
      _hasAmb = h.hasAmbulance;
      _lat = h.lat;
      _lng = h.lng;
    }
  }

  @override
  void dispose() {
    for (final c in [_nameEn, _nameTa, _spEn, _spTa, _adEn, _adTa, _phone, _emerg, _hrEn, _hrTa, _noEn, _noTa]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _nameEn.text.trim().isNotEmpty ? _nameEn.text.trim() : _nameTa.text.trim();
    if (name.isEmpty) {
      setState(() => _error = app.tr('Please enter the hospital name.', 'மருத்துவ மையத்தின் பெயரை உள்ளிடவும்.'));
      return;
    }
    final phone = _phone.text.trim();
    if (phone.length < 6) {
      setState(() => _error = app.tr('Please enter a phone number.', 'தொலைபேசி எண்ணை உள்ளிடவும்.'));
      return;
    }
    final ok = await requireLogin(context,
        whyEn: 'Please log in to add a hospital.', whyTa: 'மருத்துவ மையத்தைச் சேர்க்க உள்நுழையவும்.');
    if (!ok || !mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final body = <String, dynamic>{
      'nameEn': _nameEn.text.trim().isEmpty ? name : _nameEn.text.trim(),
      'nameTa': _nameTa.text.trim(),
      'kind': _kind,
      'specialitiesEn': _spEn.text.trim(),
      'specialitiesTa': _spTa.text.trim(),
      'addressEn': _adEn.text.trim(),
      'addressTa': _adTa.text.trim(),
      'phone': phone,
      'emergencyPhone': _emerg.text.trim(),
      'hoursEn': _hrEn.text.trim(),
      'hoursTa': _hrTa.text.trim(),
      'is24x7': _is24,
      'hasEmergency': _hasEmerg,
      'hasAmbulance': _hasAmb,
      'notesEn': _noEn.text.trim(),
      'notesTa': _noTa.text.trim(),
      'latitude': _lat,
      'longitude': _lng,
    };
    try {
      final id = widget.edit?.id;
      final r = await BusApi.post(id == null ? '/hospitals/mine' : '/hospitals/mine/$id', body);
      if (!mounted) return;
      final live = r is Map && r['status'] == 'Approved';
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          icon: Icon(live ? Icons.check_circle_rounded : Icons.hourglass_top_rounded, color: live ? kGreen : kNxGold, size: 40),
          title: Text(live ? app.tr('Added', 'சேர்க்கப்பட்டது') : app.tr('Sent for approval', 'ஒப்புதலுக்கு அனுப்பப்பட்டது'), style: ts(19, weight: FontWeight.w800, color: kNxInk)),
          content: Text(
            live
                ? app.tr('Your hospital is now visible to everyone.', 'உங்கள் மருத்துவ மையம் இப்போது அனைவருக்கும் தெரியும்.')
                : app.tr('It will appear in the list after it is approved. You can see the status in "My entries".',
                    'ஒப்புதல் கிடைத்ததும் பட்டியலில் தெரியும். "என் பதிவுகள்" பகுதியில் நிலையைப் பார்க்கலாம்.'),
            textAlign: TextAlign.center,
            style: ts(15, color: kNxMuted, height: 1.4),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(app.tr('OK', 'சரி')))],
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = BusApi.friendly(e);
      });
    }
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Text(t, style: ts(14, weight: FontWeight.w800, color: kNxInk)),
      );

  Widget _field(TextEditingController c, String hint, {int lines = 1, TextInputType? type}) => Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kNxBorder, width: 1.2)),
        child: TextField(
          controller: c,
          minLines: lines,
          maxLines: lines,
          keyboardType: type,
          style: ts(16, color: kNxInk),
          decoration: InputDecoration(
            border: InputBorder.none,
            hintText: hint,
            hintStyle: ts(15, color: kNxMuted),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          ),
        ),
      );

  Widget _kindChip(String key, String label) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: GestureDetector(
          onTap: () => setState(() => _kind = key),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: _kind == key ? kNxSoft : Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: _kind == key ? kNxNavy.withAlpha(90) : kNxBorder, width: 1.4),
            ),
            child: Text(label, style: ts(14, weight: _kind == key ? FontWeight.w800 : FontWeight.w600, color: kNxNavy)),
          ),
        ),
      );

  Widget _switch(String label, bool v, ValueChanged<bool> on) => Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kNxBorder, width: 1.2)),
        child: Row(children: [
          Expanded(child: Text(label, style: ts(15, weight: FontWeight.w700, color: kNxInk))),
          Switch(value: v, activeColor: kNxNavy, onChanged: on),
        ]),
      );

  Future<void> _pickLocation() async {
    final r = await Navigator.push<LatLng>(
      context,
      MaterialPageRoute<LatLng>(builder: (_) => HospitalLocationPicker(initial: (_lat != null && _lng != null) ? LatLng(_lat!, _lng!) : null)),
    );
    if (r != null && mounted) setState(() { _lat = r.latitude; _lng = r.longitude; });
  }

  Widget _locationCard() {
    final has = _lat != null && _lng != null;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kNxBorder, width: 1.2)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(has ? Icons.location_on_rounded : Icons.location_off_outlined, color: has ? kGreen : kNxMuted, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              has ? app.tr('Location is set. People can tap Directions.', 'இடம் குறிக்கப்பட்டது. மக்கள் "வழி" பொத்தானை அழுத்தலாம்.')
                  : app.tr('Location not set. Directions button will stay off for this hospital.', 'இடம் குறிக்கப்படவில்லை. இந்த மருத்துவ மையத்திற்கு "வழி" பொத்தான் வேலை செய்யாது.'),
              style: ts(14, color: kNxInk, height: 1.35),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _pickLocation,
          icon: const Icon(Icons.map_rounded, size: 20),
          label: Text(has ? app.tr('Change on map', 'வரைபடத்தில் மாற்று') : app.tr('Choose on map', 'வரைபடத்தில் தேர்ந்தெடு')),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.edit != null;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => Scaffold(
        backgroundColor: kNxBg,
        body: Column(children: [
          const NxTopBar(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 30),
              children: [
                NxHero(
                  eyebrow: app.tr('Directory', 'வழிகாட்டி'),
                  title: editing ? app.tr('Edit hospital', 'மாற்றம் செய்') : app.tr('Add hospital', 'மருத்துவ மையம் சேர்'),
                  subtitle: app.tr('It will be shown after approval.', 'ஒப்புதலுக்குப் பிறகு பட்டியலில் தெரியும்.'),
                  place: app.tr('Aruppukottai', 'அருப்புக்கோட்டை'),
                  icon: Icons.add_business_rounded,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _label(app.tr('Name (English) *', 'பெயர் (ஆங்கிலம்) *')),
                    _field(_nameEn, app.tr('Hospital name', 'மருத்துவ மையத்தின் பெயர்')),
                    _label(app.tr('Name (Tamil)', 'பெயர் (தமிழ்)')),
                    _field(_nameTa, app.tr('Name in Tamil', 'தமிழில் பெயர்')),
                    _label(app.tr('Type', 'வகை')),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: [
                        _kindChip('Government', app.tr('Government', 'அரசு')),
                        _kindChip('Private', app.tr('Private', 'தனியார்')),
                        _kindChip('Clinic', app.tr('Clinic', 'கிளினிக்')),
                        _kindChip('Lab', app.tr('Lab / Scan', 'லேப் / ஸ்கேன்')),
                      ]),
                    ),
                    _label(app.tr('Specialities', 'சிறப்புகள்')),
                    _field(_spEn, app.tr('e.g. General, Child care, Dental', 'எ.கா. பொது, குழந்தை, பல்')),
                    const SizedBox(height: 8),
                    _field(_spTa, app.tr('Specialities in Tamil', 'தமிழில் சிறப்புகள்')),
                    _label(app.tr('Address', 'முகவரி')),
                    _field(_adEn, app.tr('Address', 'முகவரி'), lines: 2),
                    const SizedBox(height: 8),
                    _field(_adTa, app.tr('Address in Tamil', 'தமிழில் முகவரி'), lines: 2),
                    _label(app.tr('Phone *', 'தொலைபேசி *')),
                    _field(_phone, app.tr('Phone number', 'தொலைபேசி எண்'), type: TextInputType.phone),
                    _label(app.tr('Emergency number', 'அவசர எண்')),
                    _field(_emerg, app.tr('Optional', 'விருப்பம்'), type: TextInputType.phone),
                    _label(app.tr('Timings', 'நேரம்')),
                    _field(_hrEn, app.tr('e.g. 9 AM - 8 PM', 'எ.கா. காலை 9 - இரவு 8')),
                    const SizedBox(height: 8),
                    _field(_hrTa, app.tr('Timings in Tamil', 'தமிழில் நேரம்')),
                    _switch(app.tr('Open 24 hours', '24 மணி நேரமும் திறந்திருக்கும்'), _is24, (v) => setState(() => _is24 = v)),
                    _switch(app.tr('Emergency care', 'அவசர சிகிச்சை'), _hasEmerg, (v) => setState(() => _hasEmerg = v)),
                    _switch(app.tr('Ambulance', 'ஆம்புலன்ஸ்'), _hasAmb, (v) => setState(() => _hasAmb = v)),
                    _label(app.tr('Location on map', 'வரைபடத்தில் இடம்')),
                    _locationCard(),
                    _label(app.tr('Notes', 'குறிப்புகள்')),
                    _field(_noEn, app.tr('Anything else people should know', 'மற்றவர்கள் தெரிந்துகொள்ள வேண்டியவை'), lines: 2),
                    const SizedBox(height: 8),
                    _field(_noTa, app.tr('Notes in Tamil', 'தமிழில் குறிப்புகள்'), lines: 2),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: Text(_error!, style: ts(14, weight: FontWeight.w700, color: kRed)),
                      ),
                    const SizedBox(height: 20),
                    _saving
                        ? const Center(child: CircularProgressIndicator())
                        : NxButton(editing ? app.tr('Save and send again', 'சேமித்து மீண்டும் அனுப்பு') : app.tr('Send for approval', 'ஒப்புதலுக்கு அனுப்பு'), icon: Icons.send_rounded, onTap: _save),
                  ]),
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

/// The person's own hospital entries with their status (Pending / Approved / Rejected + the reason).
class MyHospitalsScreen extends StatefulWidget {
  const MyHospitalsScreen({super.key});

  @override
  State<MyHospitalsScreen> createState() => _MyHospitalsScreenState();
}

class _MyHospitalsScreenState extends State<MyHospitalsScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final ok = await requireLogin(context,
        whyEn: 'Please log in to see your entries.', whyTa: 'உங்கள் பதிவுகளைப் பார்க்க உள்நுழையவும்.');
    if (!ok || !mounted) {
      if (mounted) Navigator.pop(context);
      return;
    }
    try {
      final d = await BusApi.get('/hospitals/mine');
      if (!mounted) return;
      setState(() {
        _items = d is List ? d.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = BusApi.friendly(e);
        _loading = false;
      });
    }
  }

  Widget _status(String st) {
    switch (st) {
      case 'Approved':
        return hospitalTag(app.tr('Approved', 'ஒப்புதல் கிடைத்தது'), color: kGreen, bg: const Color(0xFFE6F4EA));
      case 'Rejected':
        return hospitalTag(app.tr('Rejected', 'நிராகரிக்கப்பட்டது'), color: kRed, bg: const Color(0xFFFCE8E6));
      default:
        return hospitalTag(app.tr('Waiting for approval', 'ஒப்புதலுக்கு காத்திருக்கிறது'), color: kNxGoldDark, bg: const Color(0xFFFBF1DC));
    }
  }

  Widget _card(Map<String, dynamic> m) {
    final h = Hospital.fromJson(m);
    final st = (m['status'] ?? 'Pending').toString();
    final note = (m['reviewNote'] ?? '').toString();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: kNxBorder, width: 1.2)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(h.name, style: ts(17, weight: FontWeight.w800, color: kNxInk)),
        const SizedBox(height: 4),
        Text([h.kindLabel, h.phone].where((x) => x.isNotEmpty).join(' · '), style: ts(14, color: kNxMuted)),
        const SizedBox(height: 8),
        _status(st),
        if (st == 'Rejected' && note.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(app.tr('Reason: $note', 'காரணம்: $note'), style: ts(13.5, color: kRed, height: 1.35)),
          ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () async {
              final done = await Navigator.push<bool>(context, MaterialPageRoute<bool>(builder: (_) => HospitalSubmitScreen(edit: h)));
              if (done == true) _load();
            },
            icon: const Icon(Icons.edit_rounded, size: 18),
            label: Text(app.tr('Edit', 'மாற்று')),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                padding: const EdgeInsets.only(bottom: 28),
                children: [
                  NxHero(
                    eyebrow: app.tr('Directory', 'வழிகாட்டி'),
                    title: app.tr('My entries', 'என் பதிவுகள்'),
                    subtitle: app.tr('Hospitals you added and their status.', 'நீங்கள் சேர்த்த மருத்துவ மையங்களும் அவற்றின் நிலையும்.'),
                    place: app.tr('Aruppukottai', 'அருப்புக்கோட்டை'),
                    icon: Icons.fact_check_rounded,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                    child: _loading
                        ? const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: CircularProgressIndicator()))
                        : _error != null
                            ? Padding(padding: const EdgeInsets.only(top: 40), child: Text(_error!, textAlign: TextAlign.center, style: ts(16, color: kNxMuted)))
                            : _items.isEmpty
                                ? Padding(
                                    padding: const EdgeInsets.only(top: 40),
                                    child: Text(app.tr('You have not added any hospital yet.', 'நீங்கள் இன்னும் எதையும் சேர்க்கவில்லை.'),
                                        textAlign: TextAlign.center, style: ts(16, color: kNxMuted)),
                                  )
                                : Column(children: [for (final m in _items) _card(m)]),
                  ),
                ],
              ),
            ),
          ),
        ]),
      ),
    );
  }
}


/// Tap on the map where the hospital is, then press Use this place. Returns the [LatLng].
class HospitalLocationPicker extends StatefulWidget {
  final LatLng? initial;

  const HospitalLocationPicker({super.key, this.initial});

  @override
  State<HospitalLocationPicker> createState() => _HospitalLocationPickerState();
}

class _HospitalLocationPickerState extends State<HospitalLocationPicker> {
  LatLng? _pin;

  @override
  void initState() {
    super.initState();
    _pin = widget.initial;
  }

  @override
  Widget build(BuildContext context) {
    final pin = _pin;
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => Scaffold(
        backgroundColor: kNxBg,
        body: Column(children: [
          const NxTopBar(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
            child: Text(
              app.tr('Zoom the map and tap exactly where the hospital is.', 'வரைபடத்தை பெரிதாக்கி, மருத்துவ மையம் இருக்கும் இடத்தில் தொடவும்.'),
              style: ts(15, weight: FontWeight.w700, color: kNxInk, height: 1.35),
            ),
          ),
          Expanded(
            child: Stack(children: [
              FlutterMap(
                options: MapOptions(
                  initialCenter: widget.initial ?? kHomePoint,
                  initialZoom: widget.initial == null ? 14 : 17,
                  onTap: (tapPos, point) => setState(() => _pin = point),
                ),
                children: [
                  TileLayer(urlTemplate: kTileUrl, userAgentPackageName: kTileAgent),
                  if (pin != null)
                    MarkerLayer(markers: [
                      Marker(point: pin, width: 48, height: 48, alignment: Alignment.topCenter, child: const Icon(Icons.location_on, size: 46, color: kNxGold)),
                    ]),
                ],
              ),
              Positioned(
                left: 6,
                bottom: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  color: Colors.white70,
                  child: Text('© OpenStreetMap contributors', style: ts(10, color: kNxMuted)),
                ),
              ),
            ]),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Opacity(
                opacity: pin == null ? 0.45 : 1,
                child: NxButton(app.tr('Use this place', 'இந்த இடத்தை பயன்படுத்து'), icon: Icons.check_rounded, onTap: () {
                  if (pin != null) Navigator.pop(context, pin);
                }),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
