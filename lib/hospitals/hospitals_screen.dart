import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../bus/bus_api.dart';
import '../bus/bus_repo.dart';
import '../new_header.dart';
import '../theme.dart';
import 'hospital_submit.dart';

class Hospital {
  final int id;
  final String nameEn, nameTa, kind, specEn, specTa, addrEn, addrTa, phone, emergency, hoursEn, hoursTa, picture, noteEn, noteTa;
  final bool is24x7, hasEmergency, hasAmbulance;
  final double? lat, lng;

  Hospital.fromJson(Map<String, dynamic> j)
      : id = (j['hospitalId'] as num?)?.toInt() ?? 0,
        nameEn = (j['nameEn'] ?? '').toString(),
        nameTa = (j['nameTa'] ?? '').toString(),
        kind = (j['kind'] ?? 'Private').toString(),
        specEn = (j['specialitiesEn'] ?? '').toString(),
        specTa = (j['specialitiesTa'] ?? '').toString(),
        addrEn = (j['addressEn'] ?? '').toString(),
        addrTa = (j['addressTa'] ?? '').toString(),
        phone = (j['phone'] ?? '').toString(),
        emergency = (j['emergencyPhone'] ?? '').toString(),
        hoursEn = (j['hoursEn'] ?? '').toString(),
        hoursTa = (j['hoursTa'] ?? '').toString(),
        picture = (j['pictureFile'] ?? '').toString(),
        noteEn = (j['notesEn'] ?? '').toString(),
        noteTa = (j['notesTa'] ?? '').toString(),
        is24x7 = j['is24x7'] == true,
        hasEmergency = j['hasEmergency'] == true,
        hasAmbulance = j['hasAmbulance'] == true,
        lat = (j['latitude'] as num?)?.toDouble(),
        lng = (j['longitude'] as num?)?.toDouble();

  String get name => app.tr(nameEn, nameTa);
  String get spec => app.tr(specEn, specTa);
  String get addr => app.tr(addrEn, addrTa);
  String get note => app.tr(noteEn, noteTa);
  String get hours => is24x7 ? app.tr('Open 24 hours', '24 மணி நேரமும் திறந்திருக்கும்') : app.tr(hoursEn, hoursTa);
  String get kindLabel {
    switch (kind) {
      case 'Government':
        return app.tr('Government', 'அரசு');
      case 'Clinic':
        return app.tr('Clinic', 'கிளினிக்');
      case 'Lab':
        return app.tr('Lab / Scan', 'லேப் / ஸ்கேன்');
      default:
        return app.tr('Private', 'தனியார்');
    }
  }
}

const String _kCache = 'hospitals.cache';

/// Hospitals directory: government and private hospitals, clinics and labs of the town with call and directions.
class HospitalsScreen extends StatefulWidget {
  const HospitalsScreen({super.key});

  @override
  State<HospitalsScreen> createState() => _HospitalsScreenState();
}

class _HospitalsScreenState extends State<HospitalsScreen> {
  List<Hospital> _all = [];
  bool _loading = true;
  String? _error;
  String _filter = 'all';
  final TextEditingController _q = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  List<Hospital> _parse(dynamic data) {
    final out = <Hospital>[];
    if (data is List) {
      for (final e in data) {
        if (e is Map) out.add(Hospital.fromJson(Map<String, dynamic>.from(e)));
      }
    }
    return out;
  }

  Future<void> _load() async {
    final cached = app.getString(_kCache);
    if (cached != null && cached.isNotEmpty) {
      try {
        final list = _parse(jsonDecode(cached));
        if (list.isNotEmpty && mounted) setState(() { _all = list; _loading = false; });
      } catch (_) {}
    }
    try {
      final data = await BusApi.get('/hospitals');
      final list = _parse(data);
      await app.setString(_kCache, jsonEncode(data));
      if (!mounted) return;
      setState(() { _all = list; _loading = false; _error = null; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _loading = false; if (_all.isEmpty) _error = BusApi.friendly(e); });
    }
  }

  bool _match(Hospital h) {
    switch (_filter) {
      case 'govt':
        if (h.kind != 'Government') return false;
        break;
      case 'private':
        if (h.kind != 'Private') return false;
        break;
      case 'clinic':
        if (h.kind != 'Clinic' && h.kind != 'Lab') return false;
        break;
      case 'h24':
        if (!h.is24x7 && !h.hasEmergency) return false;
        break;
    }
    final q = _q.text.trim().toLowerCase();
    if (q.isEmpty) return true;
    return '${h.nameEn} ${h.nameTa} ${h.specEn} ${h.specTa} ${h.addrEn} ${h.addrTa}'.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final list = _all.where(_match).toList();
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
                      padding: const EdgeInsets.only(bottom: 28),
                      children: [
                        NxHero(
                          eyebrow: app.tr('Directory', 'வழிகாட்டி'),
                          title: app.tr('Hospitals', 'மருத்துவ மையங்கள்'),
                          subtitle: app.tr('Government and private hospitals, clinics and labs.', 'அரசு, தனியார் மருத்துவமனைகள், கிளினிக்குகள், லேப்கள்.'),
                          place: app.tr('Aruppukottai', 'அருப்புக்கோட்டை'),
                          asset: 'hospitals',
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          Expanded(child: _addBtn(Icons.add_business_rounded, app.tr('Add hospital', 'சேர்'), primary: true, onTap: () async {
                            final done = await Navigator.push<bool>(context, MaterialPageRoute<bool>(builder: (_) => const HospitalSubmitScreen()));
                            if (done == true) _load();
                          })),
                          const SizedBox(width: 10),
                          Expanded(child: _addBtn(Icons.fact_check_outlined, app.tr('My entries', 'என் பதிவுகள்'), onTap: () {
                            Navigator.push<void>(context, MaterialPageRoute<void>(builder: (_) => const MyHospitalsScreen()));
                          })),
                        ]),
                        const SizedBox(height: 14),
                        _search(),
                        const SizedBox(height: 12),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(children: [
                            _chip('all', app.tr('All', 'அனைத்தும்')),
                            _chip('govt', app.tr('Government', 'அரசு')),
                            _chip('private', app.tr('Private', 'தனியார்')),
                            _chip('clinic', app.tr('Clinic & Lab', 'கிளினிக் / லேப்')),
                            _chip('h24', app.tr('24 hrs / Emergency', '24 மணி / அவசரம்')),
                          ]),
                        ),
                        const SizedBox(height: 16),
                        if (_loading && _all.isEmpty)
                          const Padding(padding: EdgeInsets.only(top: 50), child: Center(child: CircularProgressIndicator()))
                        else if (_error != null)
                          _message(Icons.cloud_off_rounded, _error!, retry: true)
                        else if (list.isEmpty)
                          _message(Icons.local_hospital_outlined, _all.isEmpty ? app.tr('No hospitals added yet.', 'மருத்துவ மையங்கள் இன்னும் சேர்க்கப்படவில்லை.') : app.tr('Nothing found. Try another word.', 'எதுவும் கிடைக்கவில்லை. வேறு சொல்லை முயற்சிக்கவும்.'))
                        else
                          for (final h in list) _HospitalCard(h, onTap: () => _open(h)),
                          ]),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
        );
      },
    );
  }

  Widget _addBtn(IconData icon, String label, {required VoidCallback onTap, bool primary = false}) => Material(
        color: primary ? kNxNavy : Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 13),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: primary ? kNxNavy : kNxBorder, width: 1.4)),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 20, color: primary ? Colors.white : kNxNavy),
              const SizedBox(width: 8),
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, weight: FontWeight.w800, color: primary ? Colors.white : kNxNavy))),
            ]),
          ),
        ),
      );

  Widget _search() => Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kNxBorder, width: 1.2)),
        child: TextField(
          controller: _q,
          onChanged: (_) => setState(() {}),
          style: ts(16, color: kNxInk),
          decoration: InputDecoration(
            border: InputBorder.none,
            hintText: app.tr('Search hospital or speciality', 'மருத்துவ மையம் அல்லது சிறப்பு தேடுங்கள்'),
            hintStyle: ts(15, color: kNxMuted),
            prefixIcon: const Icon(Icons.search_rounded, color: kNxMuted),
            contentPadding: const EdgeInsets.symmetric(vertical: 15),
          ),
        ),
      );

  Widget _chip(String key, String label) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: GestureDetector(
          onTap: () => setState(() => _filter = key),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: _filter == key ? kNxSoft : Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: _filter == key ? kNxNavy.withAlpha(90) : kNxBorder, width: 1.4),
            ),
            child: Text(label, style: ts(14, weight: _filter == key ? FontWeight.w800 : FontWeight.w600, color: kNxNavy)),
          ),
        ),
      );

  Widget _message(IconData icon, String text, {bool retry = false}) => Padding(
        padding: const EdgeInsets.only(top: 40),
        child: Column(children: [
          Icon(icon, size: 46, color: kNxBorder),
          const SizedBox(height: 10),
          Text(text, textAlign: TextAlign.center, style: ts(16, color: kNxMuted, height: 1.4)),
          if (retry) ...[
            const SizedBox(height: 12),
            TextButton(onPressed: () { setState(() { _loading = true; _error = null; }); _load(); }, child: Text(app.tr('Try again', 'மீண்டும் முயற்சி'))),
          ],
        ]),
      );

  void _open(Hospital h) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _HospitalSheet(h),
    );
  }
}

Future<void> _launch(String url) async {
  try {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {}
}

String _digits(String p) => p.replaceAll(RegExp(r'[^0-9+]'), '');

class _Pic extends StatelessWidget {
  final Hospital h;
  final double w;
  final double ht;

  const _Pic(this.h, this.w, this.ht);

  @override
  Widget build(BuildContext context) {
    final url = h.picture.isEmpty ? null : repo.mediaUrl(h.picture);
    final fallback = Center(child: Icon(Icons.local_hospital_rounded, color: kNxGold, size: ht * 0.42));
    return Container(
      width: w,
      height: ht,
      decoration: BoxDecoration(color: kNxSoft, borderRadius: BorderRadius.circular(18), border: Border.all(color: kNxBorder)),
      clipBehavior: Clip.antiAlias,
      child: url == null ? fallback : CachedNetworkImage(imageUrl: url, fit: BoxFit.cover, errorWidget: (_, __, ___) => fallback, placeholder: (_, __) => fallback),
    );
  }
}

Widget hospitalTag(String text, {Color color = kNxNavy, Color bg = kNxSoft}) => _tag(text, color: color, bg: bg);

Widget _tag(String text, {Color color = kNxNavy, Color bg = kNxSoft}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Text(text, style: ts(12, weight: FontWeight.w700, color: color)),
    );

class _HospitalCard extends StatelessWidget {
  final Hospital h;
  final VoidCallback onTap;

  const _HospitalCard(this.h, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: kNxBorder, width: 1.2)),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _Pic(h, 78, 78),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(h.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(17, weight: FontWeight.w800, color: kNxInk, height: 1.2)),
                  if (h.spec.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(h.spec, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14, color: kNxMuted)),
                  ],
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    _tag(h.kindLabel),
                    if (h.is24x7) _tag('24 hrs', color: kGreen, bg: const Color(0xFFE6F4EA)),
                    if (h.hasEmergency) _tag(app.tr('Emergency', 'அவசரம்'), color: kRed, bg: const Color(0xFFFCE8E6)),
                    if (h.hasAmbulance) _tag(app.tr('Ambulance', 'ஆம்புலன்ஸ்')),
                  ]),
                ]),
              ),
              if (h.phone.isNotEmpty || h.emergency.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: GestureDetector(
                    onTap: () => _launch('tel:${_digits(h.emergency.isNotEmpty ? h.emergency : h.phone)}'),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(color: kNxNavy, shape: BoxShape.circle),
                      child: const Icon(Icons.call_rounded, color: Colors.white, size: 22),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _HospitalSheet extends StatelessWidget {
  final Hospital h;

  const _HospitalSheet(this.h);

  Widget _row(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 21, color: kNxGold),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: ts(15, color: kNxInk, height: 1.4))),
        ]),
      );

  Widget _btn(String label, IconData icon, VoidCallback? onTap, {bool primary = true}) => Expanded(
        child: Material(
          color: onTap == null ? const Color(0xFFEEF1F5) : (primary ? kNxNavy : kNxSoft),
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 20, color: onTap == null ? const Color(0xFFA9B3C1) : (primary ? Colors.white : kNxNavy)),
                const SizedBox(width: 8),
                Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, weight: FontWeight.w800, color: onTap == null ? const Color(0xFFA9B3C1) : (primary ? Colors.white : kNxNavy)))),
              ]),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final hasMap = h.lat != null && h.lng != null;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(22, 14, 22, 22 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: kNxBorder, borderRadius: BorderRadius.circular(3)))),
          const SizedBox(height: 16),
          LayoutBuilder(builder: (context, c) => _Pic(h, c.maxWidth, 170)),
          const SizedBox(height: 14),
          Text(h.name, style: ts(24, weight: FontWeight.w800, color: kNxInk, height: 1.2)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            _tag(h.kindLabel),
            if (h.is24x7) _tag('24 hrs', color: kGreen, bg: const Color(0xFFE6F4EA)),
            if (h.hasEmergency) _tag(app.tr('Emergency', 'அவசரம்'), color: kRed, bg: const Color(0xFFFCE8E6)),
            if (h.hasAmbulance) _tag(app.tr('Ambulance', 'ஆம்புலன்ஸ்')),
          ]),
          const SizedBox(height: 16),
          if (h.spec.isNotEmpty) _row(Icons.medical_services_outlined, h.spec),
          if (h.addr.isNotEmpty) _row(Icons.place_outlined, h.addr),
          if (h.hours.isNotEmpty) _row(Icons.schedule_rounded, h.hours),
          if (h.phone.isNotEmpty) _row(Icons.call_outlined, h.phone),
          if (h.emergency.isNotEmpty) _row(Icons.emergency_outlined, '${app.tr('Emergency', 'அவசரம்')}: ${h.emergency}'),
          if (h.note.isNotEmpty) _row(Icons.info_outline_rounded, h.note),
          if (!hasMap)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(app.tr('Map location is not added for this place.', 'இந்த இடத்திற்கு வரைபட இருப்பிடம் சேர்க்கப்படவில்லை.'), style: ts(13, color: kNxMuted)),
            ),
          const SizedBox(height: 6),
          Row(children: [
            if (h.phone.isNotEmpty) _btn(app.tr('Call', 'அழை'), Icons.call_rounded, () => _launch('tel:${_digits(h.phone)}')),
            if (h.phone.isNotEmpty) const SizedBox(width: 10),
            if (h.emergency.isNotEmpty) _btn(app.tr('Emergency', 'அவசரம்'), Icons.emergency_rounded, () => _launch('tel:${_digits(h.emergency)}'), primary: false),
            if (h.emergency.isNotEmpty) const SizedBox(width: 10),
            _btn(
              app.tr('Directions', 'வழி'),
              Icons.directions_rounded,
              hasMap ? () => _launch('https://www.google.com/maps/dir/?api=1&destination=${h.lat},${h.lng}') : null,
              primary: false,
            ),
          ]),
        ]),
      ),
    );
  }
}
