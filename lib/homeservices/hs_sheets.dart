import 'package:flutter/material.dart';

import '../app_state.dart';
import '../auth/auth_guard.dart';
import '../bus/bus_api.dart';
import '../theme.dart' hide ts;
import '../theme.dart' as th show ts;
import 'hs_common.dart';

/// Same font rule as Bus Timings: 2 pt smaller in Tamil, and a little lighter weight.
TextStyle _ts(double size, {FontWeight weight = FontWeight.w500, Color color = kInk, double? height}) =>
    th.ts(app.lang == 'ta' ? size - 2 : size, weight: weight == FontWeight.w800 ? FontWeight.w700 : weight, color: color, height: height);


/// Step A (local technicians) and step B (time slot + quick issue) of one service. Returns true when a request was made.
Future<bool?> showHsSheet(BuildContext context, Map<String, dynamic> cat, Map<String, dynamic> settings) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (c) => hsScale(c, _HsSheet(cat: cat, settings: settings)),
  );
}

class _HsSheet extends StatefulWidget {
  final Map<String, dynamic> cat;
  final Map<String, dynamic> settings;
  const _HsSheet({required this.cat, required this.settings});

  @override
  State<_HsSheet> createState() => _HsSheetState();
}

class _HsSheetState extends State<_HsSheet> {
  List<Map<String, dynamic>> _techs = [];
  List<Map<String, dynamic>> _issues = [];
  bool _loading = true;
  String? _err;
  bool _busy = false;
  Map<String, dynamic>? _tech; // chosen technician = step B
  String _slot = 'morning';
  int? _issue;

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
      final r = await BusApi.get('/homeservices/categories/${widget.cat['categoryId']}/techs') as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _techs = hsRows(r['techs']);
        _issues = hsRows(r['issues']);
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

  Future<void> _book(String type) async {
    final t = _tech;
    if (t == null || _busy) return;
    if (!await requireLogin(context, whyEn: 'Please login to book a technician.', whyTa: 'பணியாளரை புக் செய்ய உள்நுழையவும்.')) return;
    setState(() => _busy = true);
    try {
      await BusApi.post('/homeservices/book', <String, dynamic>{
        'techId': t['techId'],
        'slotId': _slot,
        'bookType': type,
        if (_issue != null) 'issueId': _issue,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        hsMsg(context, BusApi.friendly(e));
      }
    }
  }

  String _exp(Map<String, dynamic> t) {
    final y = hs(t['expYears']);
    final km = hs(t['distanceKm']);
    if (app.lang == 'ta') return '$y வருட அனுபவம்${km.isEmpty ? '' : ' • $km கி.மீ'}';
    return '$y Yrs Exp${km.isEmpty ? '' : ' • $km km away'}';
  }

  String get _price => app.tr('Starting ₹${hsNum(widget.cat['startingPrice']).toStringAsFixed(0)}', 'ஆரம்பம் ₹${hsNum(widget.cat['startingPrice']).toStringAsFixed(0)}');

  @override
  Widget build(BuildContext context) {
    final cat = widget.cat;
    final tone = hsTone(hs(cat['tone']));
    final count = _techs.length;
    final plural = hsT(cat, 'pluralEn', 'pluralTa').isEmpty ? hsT(cat, 'nameEn', 'nameTa') : hsT(cat, 'pluralEn', 'pluralTa');
    final title = _loading ? hsT(cat, 'nameEn', 'nameTa') : app.tr('$count $plural in Aruppukottai', 'அருப்புக்கோட்டையில் $count $plural');
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
      decoration: const BoxDecoration(color: kHsBg, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 10),
        Container(width: 40, height: 4, decoration: BoxDecoration(color: const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(4))),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 14, 8),
          child: Row(children: [
            Container(width: 46, height: 46, decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(16), border: Border.all(color: tone.line)), child: Icon(hsIcon(hs(cat['iconKey'])), size: 22, color: tone.fg)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: _ts(15.5, weight: FontWeight.w800)),
                const SizedBox(height: 3),
                Row(children: [
                  Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: const Color(0xFFE3EAF6), borderRadius: BorderRadius.circular(10)), child: Text(_price, style: _ts(10.5, weight: FontWeight.w800, color: kBrandDark))),
                  const SizedBox(width: 8),
                  Expanded(child: Text(hsT(cat, 'descEn', 'descTa'), maxLines: 1, overflow: TextOverflow.ellipsis, style: _ts(11, color: kMuted))),
                ]),
              ]),
            ),
            GestureDetector(onTap: () => Navigator.pop(context, false), child: Container(width: 36, height: 36, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: const Icon(Icons.close_rounded, size: 18))),
          ]),
        ),
        const Divider(height: 1, color: Color(0xFFE3EAF6)),
        Flexible(child: _tech == null ? _directory() : _slotStep()),
      ]),
    );
  }

  // ---------- step A: local technicians ----------
  Widget _directory() {
    if (_loading) return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
    if (_err != null) return Padding(padding: const EdgeInsets.all(30), child: Center(child: Text(_err!, textAlign: TextAlign.center, style: _ts(12.5, color: kRed))));
    if (_techs.isEmpty) return Padding(padding: const EdgeInsets.all(30), child: Center(child: Text(app.tr('No technicians yet for this service.', 'இந்த சேவைக்கு இன்னும் பணியாளர்கள் இல்லை.'), style: _ts(13, color: kMuted))));
    return ListView(
      shrinkWrap: true,
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + MediaQuery.of(context).padding.bottom),
      children: [
        Text(app.tr('Tap Call to talk directly or Book to pick a time slot', 'நேரடியாக பேச Call அல்லது நேரம் தேர்வு செய்ய Book தட்டவும்'), style: _ts(11.5, weight: FontWeight.w600, color: kMuted)),
        const SizedBox(height: 10),
        for (final t in _techs) Padding(padding: const EdgeInsets.only(bottom: 12), child: _techCard(t)),
      ],
    );
  }

  Widget _avatar(Map<String, dynamic> t) {
    final cols = hsAvatar((t['techId'] as num?)?.toInt() ?? 0);
    return SizedBox(
      width: 52,
      height: 52,
      child: Stack(clipBehavior: Clip.none, children: [
        Container(width: 48, height: 48, alignment: Alignment.center, decoration: BoxDecoration(gradient: LinearGradient(colors: cols), borderRadius: BorderRadius.circular(16)), child: Text(hs(t['initials']), style: _ts(14, weight: FontWeight.w800, color: Colors.white))),
        if (t['isVerified'] == true) Positioned(right: 0, bottom: 0, child: Container(width: 20, height: 20, decoration: BoxDecoration(color: const Color(0xFF10B981), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)), child: const Icon(Icons.check_rounded, size: 11, color: Colors.white))),
      ]),
    );
  }

  Widget _techCard(Map<String, dynamic> t) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFE3EAF6), width: 1.5), boxShadow: kSoftShadow),
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _avatar(t),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(hsT(t, 'nameEn', 'nameTa'), maxLines: 1, overflow: TextOverflow.ellipsis, style: _ts(15, weight: FontWeight.w800))),
                if (t['isVerified'] == true) Container(margin: const EdgeInsets.only(left: 6), padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2), decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFA7F3D0))), child: Text('✓ ${app.tr('Verified', 'அங்கீகரிக்கப்பட்டவர்')}', style: _ts(9, weight: FontWeight.w800, color: const Color(0xFF047857)))),
              ]),
              const SizedBox(height: 4),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.only(top: 2), child: Icon(Icons.location_on_rounded, size: 13, color: kBrand)),
                const SizedBox(width: 4),
                Expanded(child: Text(hsT(t, 'addressEn', 'addressTa'), style: _ts(11.5, weight: FontWeight.w700, color: const Color(0xFF334155), height: 1.3))),
              ]),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 4, children: [
                Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3), decoration: BoxDecoration(color: kHsBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE3EAF6))), child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.work_rounded, size: 10, color: kBrandDark), const SizedBox(width: 4), Text(_exp(t), style: _ts(10, weight: FontWeight.w800, color: kBrandDark))])),
                Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(12)), child: Text(_price, style: _ts(10, weight: FontWeight.w800, color: const Color(0xFF334155)))),
              ]),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _btn(app.tr('Call', 'அழை'), Icons.phone_in_talk_rounded, const Color(0xFF059669), () => hsCall(hs(t['phone'])))),
          const SizedBox(width: 10),
          Expanded(
              child: _btn(app.tr('Book', 'புக் செய்'), Icons.event_available_rounded, kBrand, () => setState(() {
                    _tech = t;
                    _issue = null;
                  }))),
        ]),
      ]),
    );
  }

  Widget _btn(String label, IconData icon, Color bg, VoidCallback f, {bool outline = false}) => GestureDetector(
        onTap: f,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 8),
          decoration: BoxDecoration(color: outline ? Colors.white : bg, borderRadius: BorderRadius.circular(16), border: outline ? Border.all(color: bg, width: 1.5) : null),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, size: 15, color: outline ? bg : Colors.white), const SizedBox(width: 6), Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: _ts(12.5, weight: FontWeight.w800, color: outline ? bg : Colors.white)))]),
        ),
      );

  // ---------- step B: time slot + quick issue ----------
  Widget _slotStep() {
    final t = _tech!;
    final note = hs(widget.settings['Hs.InspectionNote']).isEmpty ? 'Inspection fee waived if service taken' : hs(widget.settings['Hs.InspectionNote']);
    return ListView(
      shrinkWrap: true,
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + MediaQuery.of(context).padding.bottom),
      children: [
        GestureDetector(
          onTap: () => setState(() => _tech = null),
          child: Row(children: [const Icon(Icons.arrow_back_rounded, size: 15, color: kBrand), const SizedBox(width: 6), Text(app.tr('Change Technician', 'பணியாளரை மாற்று'), style: _ts(12.5, weight: FontWeight.w800, color: kBrand))]),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFFE3EAF6), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE3EAF6))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _avatar(t),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${hsT(widget.cat, 'nameEn', 'nameTa')} • ${_exp(t)}', style: _ts(10.5, weight: FontWeight.w800, color: kBrandDark)),
                const SizedBox(height: 3),
                Text(hsT(t, 'nameEn', 'nameTa'), style: _ts(15, weight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(hsT(t, 'addressEn', 'addressTa'), style: _ts(11.5, weight: FontWeight.w700, color: const Color(0xFF334155), height: 1.3)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        Row(children: [const Icon(Icons.info_outline_rounded, size: 13, color: Color(0xFF059669)), const SizedBox(width: 5), Expanded(child: Text(note, style: _ts(11, weight: FontWeight.w700, color: const Color(0xFF047857))))]),
        const SizedBox(height: 14),
        Text(app.tr('Step 1 • Choose Preferred Time Slot', 'படி 1 • விருப்பமான நேரத்தைத் தேர்ந்தெடுக்கவும்'), style: _ts(12.5, weight: FontWeight.w800)),
        const SizedBox(height: 8),
        Row(children: [
          for (final id in kHsSlotIds)
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _slot = id),
                child: Container(
                  margin: EdgeInsets.only(right: id == 'evening' ? 0 : 8),
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                  decoration: BoxDecoration(color: _slot == id ? const Color(0xFFE3EAF6) : Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _slot == id ? kBrand : const Color(0xFFE3EAF6), width: 2)),
                  child: Column(children: [
                    Icon(hsSlotIcon(id), size: 18, color: _slot == id ? kBrand : const Color(0xFF94A3B8)),
                    const SizedBox(height: 4),
                    Text(hsSlotName(id), style: _ts(12, weight: FontWeight.w800, color: _slot == id ? kBrandDark : kInk)),
                    const SizedBox(height: 2),
                    Text(hsSlotTime(widget.settings, id), textAlign: TextAlign.center, style: _ts(9.5, weight: FontWeight.w700, color: _slot == id ? kBrandDark : kMuted)),
                  ]),
                ),
              ),
            ),
        ]),
        if (_issues.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: Text(app.tr('Step 2 • Quick Issue (Optional)', 'படி 2 • பிரச்சனை வகை (விருப்பம்)'), style: _ts(12.5, weight: FontWeight.w800))),
            Text(app.tr('No typing needed', 'டைப் செய்ய தேவையில்லை'), style: _ts(10, weight: FontWeight.w600, color: kMuted)),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final i in _issues)
              GestureDetector(
                onTap: () => setState(() => _issue = _issue == (i['issueId'] as num).toInt() ? null : (i['issueId'] as num).toInt()),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: _issue == (i['issueId'] as num).toInt() ? kBrand : Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: _issue == (i['issueId'] as num).toInt() ? kBrand : const Color(0xFFE3EAF6))),
                  child: Text(hsT(i, 'labelEn', 'labelTa'), style: _ts(11.5, weight: FontWeight.w800, color: _issue == (i['issueId'] as num).toInt() ? Colors.white : const Color(0xFF334155))),
                ),
              ),
          ]),
        ],
        const SizedBox(height: 18),
        _btn(app.tr('Request Callback (Free)', 'இலவச கால்பேக் கோரவும்'), Icons.phone_callback_rounded, kBrand, _busy ? () {} : () => _book('callback'), outline: true),
        const SizedBox(height: 10),
        _busy
            ? Container(padding: const EdgeInsets.symmetric(vertical: 13), alignment: Alignment.center, decoration: BoxDecoration(color: kBrand, borderRadius: BorderRadius.circular(16)), child: const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white)))
            : _btn(app.tr('Confirm Booking', 'புக்கிங் உறுதி செய்'), Icons.check_circle_rounded, kBrand, () => _book('visit')),
      ],
    );
  }
}
