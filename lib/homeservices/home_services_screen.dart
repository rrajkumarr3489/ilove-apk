import 'dart:async';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../auth/auth_guard.dart';
import '../auth/auth_service.dart';
import '../bus/bus_api.dart';
import '../theme.dart';
import 'hs_common.dart';
import 'hs_sheets.dart';

/// Home Services (design "I Love APK - Home Services (Aruppukottai)"): big service tiles, local technicians with Call / Book,
/// 2-tap slot booking, a 3-step tracker for my requests, helpdesk call.
class HomeServicesScreen extends StatefulWidget {
  const HomeServicesScreen({super.key});

  @override
  State<HomeServicesScreen> createState() => _HomeServicesScreenState();
}

class _HomeServicesScreenState extends State<HomeServicesScreen> {
  List<Map<String, dynamic>> _cats = [];
  Map<String, dynamic> _settings = {};
  List<Map<String, dynamic>> _mine = [];
  bool _loading = true;
  String? _err;
  String _tab = 'services'; // services / bookings / help
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _load();
    _loadMine();
    _poll = Timer.periodic(const Duration(seconds: 15), (_) => _loadMine());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await BusApi.get('/homeservices/home') as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _cats = hsRows(r['categories']);
        _settings = r['settings'] is Map ? Map<String, dynamic>.from(r['settings'] as Map) : <String, dynamic>{};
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

  Future<void> _loadMine() async {
    if (!auth.loggedIn) {
      if (mounted && _mine.isNotEmpty) setState(() => _mine = []);
      return;
    }
    try {
      final r = hsRows(await BusApi.get('/homeservices/requests'));
      if (mounted) setState(() => _mine = r);
    } catch (_) {}
  }

  Future<void> _refresh() async {
    await _load();
    await _loadMine();
  }

  List<Map<String, dynamic>> get _open => _mine.where((r) => r['isOpen'] == true).toList();

  String get _helpPhone => hs(_settings['Hs.HelpdeskPhone']);

  Future<void> _openService(Map<String, dynamic> cat) async {
    final done = await showHsSheet(context, cat, _settings);
    if (done == true) {
      await _loadMine();
      if (!mounted) return;
      setState(() => _tab = 'bookings');
      hsMsg(context, app.tr('Request sent! The technician will call you.', 'கோரிக்கை அனுப்பப்பட்டது! பணியாளர் உங்களை அழைப்பார்.'));
    }
  }

  Future<void> _cancel(Map<String, dynamic> r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => AlertDialog(
        title: Text(app.tr('Cancel this request?', 'கோரிக்கையை ரத்து செய்யவா?')),
        content: Text('#${hs(r['requestNo'])} • ${hsT(r, 'serviceEn', 'serviceTa')}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(app.tr('No', 'வேண்டாம்'))),
          TextButton(onPressed: () => Navigator.pop(dc, true), child: Text(app.tr('Yes, cancel', 'ஆம், ரத்து'), style: const TextStyle(color: kRed))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await BusApi.post('/homeservices/requests/${r['requestId']}/cancel', <String, dynamic>{});
      await _loadMine();
      if (mounted) hsMsg(context, app.tr('Request cancelled.', 'கோரிக்கை ரத்து செய்யப்பட்டது.'));
    } catch (e) {
      if (mounted) hsMsg(context, BusApi.friendly(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([app, auth]),
      builder: (context, _) => hsScale(
        context,
        Scaffold(
          backgroundColor: kHsBg,
          body: Column(children: [
            _header(),
            Expanded(child: RefreshIndicator(onRefresh: _refresh, child: _body())),
          ]),
          bottomNavigationBar: _nav(),
        ),
      ),
    );
  }

  // ---------- header ----------
  Widget _header() {
    final ta = app.lang == 'ta';
    return Container(
      padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 8, 16, 12),
      decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: Color(0xFFE0F2FE)))),
      child: Row(children: [
        GestureDetector(onTap: () => Navigator.pop(context), child: Container(width: 38, height: 38, decoration: BoxDecoration(color: kHsBg, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFBAE6FD))), child: const Icon(Icons.arrow_back_rounded, size: 19, color: kBrand))),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('I ❤️ APK • ${app.tr('Aruppukottai', 'அருப்புக்கோட்டை')}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(10.5, weight: FontWeight.w800, color: kBrand)),
            Text(app.tr('Home Services', 'வீட்டு சேவைகள்'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(18, weight: FontWeight.w800)),
          ]),
        ),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFBAE6FD))),
          child: Row(children: [
            GestureDetector(onTap: () => app.setLang('ta'), child: Container(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5), decoration: BoxDecoration(color: ta ? kBrand : Colors.transparent, borderRadius: BorderRadius.circular(16)), child: Text('தமிழ்', style: ts(11, weight: FontWeight.w800, color: ta ? Colors.white : kMuted)))),
            GestureDetector(onTap: () => app.setLang('en'), child: Container(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5), decoration: BoxDecoration(color: !ta ? kBrand : Colors.transparent, borderRadius: BorderRadius.circular(16)), child: Text('English', style: ts(11, weight: FontWeight.w800, color: !ta ? Colors.white : kMuted)))),
          ]),
        ),
      ]),
    );
  }

  // ---------- bottom nav ----------
  Widget _nav() {
    final n = _open.length;
    Widget item(String id, IconData icon, String label, {int badge = 0}) {
      final on = _tab == id;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _tab = id),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Stack(clipBehavior: Clip.none, children: [
                Container(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5), decoration: BoxDecoration(color: on ? const Color(0xFFE0F2FE) : Colors.transparent, borderRadius: BorderRadius.circular(18)), child: Icon(icon, size: 22, color: on ? kBrand : kMuted)),
                if (badge > 0) Positioned(right: 8, top: -2, child: Container(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1), decoration: BoxDecoration(color: const Color(0xFF10B981), borderRadius: BorderRadius.circular(10)), child: Text('$badge', style: ts(9.5, weight: FontWeight.w800, color: Colors.white)))),
              ]),
              const SizedBox(height: 2),
              Text(label, style: ts(10.5, weight: FontWeight.w800, color: on ? kBrand : kMuted)),
            ]),
          ),
        ),
      );
    }

    return Container(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom),
      decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFE0F2FE)))),
      child: Row(children: [
        item('services', Icons.grid_view_rounded, app.tr('Services', 'சேவைகள்')),
        item('bookings', Icons.assignment_rounded, app.tr('My Bookings', 'என் புக்கிங்'), badge: n),
        item('help', Icons.support_agent_rounded, app.tr('Help', 'உதவி')),
      ]),
    );
  }

  Widget _body() {
    if (_loading) return ListView(children: const [SizedBox(height: 200), Center(child: CircularProgressIndicator())]);
    if (_err != null && _cats.isEmpty) {
      return ListView(padding: const EdgeInsets.all(30), children: [
        const SizedBox(height: 100),
        Text(_err!, textAlign: TextAlign.center, style: ts(13, color: kRed)),
        const SizedBox(height: 12),
        Center(child: TextButton(onPressed: () => _load(), child: Text(app.tr('Try again', 'மீண்டும் முயற்சி')))),
      ]);
    }
    if (_tab == 'bookings') return _bookingsTab();
    if (_tab == 'help') return _helpTab();
    return _servicesTab();
  }

  // ---------- services tab ----------
  Widget _servicesTab() {
    final open = _open;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 24), children: [
      _helpBanner(),
      const SizedBox(height: 18),
      Row(children: [
        Expanded(child: Text(app.tr('Choose a Home Service', 'வீட்டு சேவையைத் தேர்ந்தெடுக்கவும்'), style: ts(16, weight: FontWeight.w800))),
      ]),
      const SizedBox(height: 2),
      Text(app.tr('Tap to view local technicians', 'உள்ளூர் பணியாளர்களைப் பார்க்க தட்டவும்'), style: ts(11.5, color: kMuted)),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (c, box) {
        final w = (box.maxWidth - 12) / 2;
        return Wrap(spacing: 12, runSpacing: 12, children: [for (final cat in _cats) SizedBox(width: w, child: _catCard(cat))]);
      }),
      const SizedBox(height: 22),
      Row(children: [
        Expanded(child: Text(app.tr('My Service Requests', 'எனது சேவை கோரிக்கைகள்'), style: ts(16, weight: FontWeight.w800))),
        Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), decoration: BoxDecoration(color: const Color(0xFFE0F2FE), borderRadius: BorderRadius.circular(12)), child: Text('${open.length} ${app.tr('Active', 'செயலில்')}', style: ts(10.5, weight: FontWeight.w800, color: kBrandDark))),
      ]),
      const SizedBox(height: 10),
      if (open.isEmpty)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF7DD3FC), style: BorderStyle.solid)),
          child: Text(app.tr('No active requests. Tap any service above to view local technicians!', 'செயலில் கோரிக்கைகள் இல்லை. மேலே உள்ள சேவையைத் தட்டி உள்ளூர் பணியாளர்களைப் பாருங்கள்!'), textAlign: TextAlign.center, style: ts(12, weight: FontWeight.w600, color: kMuted, height: 1.4)),
        )
      else
        for (final r in open) Padding(padding: const EdgeInsets.only(bottom: 12), child: _openCard(r)),
      const SizedBox(height: 14),
      _guarantee(),
    ]);
  }

  Widget _helpBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFE0F2FE), Colors.white]), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFBAE6FD))),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3), decoration: BoxDecoration(color: const Color(0xFFBAE6FD), borderRadius: BorderRadius.circular(10)), child: Text(app.tr('Elder Support • Free Help', 'மூத்தோர் உதவி • இலவச அழைப்பு'), style: ts(9.5, weight: FontWeight.w800, color: kBrandDark))),
            const SizedBox(height: 6),
            Text(app.tr('Not sure which service? Call Aruppukottai Helpdesk', 'எந்த சேவை என்று தெரியவில்லையா? அருப்புக்கோட்டை உதவி மையத்தை அழைக்கவும்'), style: ts(12.5, weight: FontWeight.w700, height: 1.35)),
          ]),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: () => hsCall(_helpPhone),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: kBrand, borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: Color(0x4D0284C7), blurRadius: 12, offset: Offset(0, 5))]),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.phone_in_talk_rounded, size: 20, color: Colors.white),
              const SizedBox(height: 3),
              Text(app.tr('1-Tap Call', '1-டேப் கால்'), style: ts(10.5, weight: FontWeight.w800, color: Colors.white)),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _catCard(Map<String, dynamic> cat) {
    final tone = hsTone(hs(cat['tone']));
    final price = app.tr('Starting ₹${hsNum(cat['startingPrice']).toStringAsFixed(0)}', 'ஆரம்பம் ₹${hsNum(cat['startingPrice']).toStringAsFixed(0)}');
    return GestureDetector(
      onTap: () => _openService(cat),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0xFFBAE6FD)), boxShadow: kSoftShadow),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: 48, height: 48, decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(16), border: Border.all(color: tone.line)), child: Icon(hsIcon(hs(cat['iconKey'])), size: 24, color: tone.fg)),
            const Spacer(),
            Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFA7F3D0))), child: Text('${hs(cat['techCount'])} ${app.tr('Nearby', 'அருகில்')}', style: ts(9.5, weight: FontWeight.w800, color: const Color(0xFF047857)))),
          ]),
          const SizedBox(height: 10),
          Text(hsT(cat, 'nameEn', 'nameTa'), maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(15, weight: FontWeight.w800, height: 1.2)),
          const SizedBox(height: 3),
          Text(hsT(cat, 'descEn', 'descTa'), maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(11, weight: FontWeight.w500, color: kMuted, height: 1.3)),
          const SizedBox(height: 10),
          Row(children: [
            Flexible(child: Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4), decoration: BoxDecoration(color: const Color(0xFFE0F2FE), borderRadius: BorderRadius.circular(12)), child: Text(price, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(10.5, weight: FontWeight.w800, color: kBrandDark)))),
            const Spacer(),
            Container(width: 24, height: 24, decoration: const BoxDecoration(color: kHsBg, shape: BoxShape.circle), child: const Icon(Icons.chevron_right_rounded, size: 16, color: kBrand)),
          ]),
        ]),
      ),
    );
  }

  Widget _guarantee() {
    final days = hs(_settings['Hs.WarrantyDays']).isEmpty ? '30' : hs(_settings['Hs.WarrantyDays']);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFA7F3D0))),
      child: Row(children: [
        const Icon(Icons.verified_user_rounded, size: 24, color: Color(0xFF059669)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(app.tr('I ❤️ APK Verified Local Technicians', 'I ❤️ APK அங்கீகரிக்கப்பட்ட உள்ளூர் பணியாளர்கள்'), style: ts(12.5, weight: FontWeight.w800, color: const Color(0xFF065F46))),
            const SizedBox(height: 2),
            Text(app.tr('Background-checked • Upfront rates • $days-day service warranty', 'நம்பகமானவர்கள் • வெளிப்படையான கட்டணம் • $days-நாள் உத்தரவாதம்'), style: ts(10.5, weight: FontWeight.w600, color: const Color(0xFF047857), height: 1.35)),
          ]),
        ),
      ]),
    );
  }

  // ---------- request cards ----------
  String _statusBadge(String st) {
    if (st == 'CallbackDone') return app.tr('Callback done', 'கால்பேக் முடிந்தது');
    if (st == 'OnTheWay') return app.tr('Technician on the way', 'பணியாளர் வருகிறார்');
    return app.tr('Request sent', 'கோரிக்கை அனுப்பப்பட்டது');
  }

  Widget _tracker(int step) {
    final labels = [app.tr('Requested', 'கோரப்பட்டது'), app.tr('Callback Done', 'கால்பேக் முடிந்தது'), app.tr('Technician On Way', 'பணியாளர் வருகிறார்')];
    return Row(children: [
      for (var i = 0; i < 3; i++)
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: i < 2 ? 6 : 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(height: 6, decoration: BoxDecoration(color: i <= step ? (i == 2 ? kBrand : const Color(0xFF10B981)) : const Color(0xFFE2E8F0), borderRadius: BorderRadius.circular(6))),
              const SizedBox(height: 4),
              Text('${i < step || (i == step && i < 2) ? '✓' : (i == step ? '●' : '○')} ${labels[i]}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(10, weight: FontWeight.w700, color: i < step || (i == step && i < 2) ? const Color(0xFF047857) : (i == step ? kBrand : kMuted))),
            ]),
          ),
        ),
    ]);
  }

  Widget _openCard(Map<String, dynamic> r) {
    final tone = hsTone(hs(r['tone']));
    final step = hsStep(hs(r['status']));
    final issue = hsT(r, 'issueEn', 'issueTa');
    final canCancel = r['canCancel'] == true;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: kBrand.withOpacity(0.55), width: 2), boxShadow: const [BoxShadow(color: Color(0x2E0284C7), blurRadius: 16, offset: Offset(0, 6))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 44, height: 44, decoration: BoxDecoration(color: tone.bg, borderRadius: BorderRadius.circular(15), border: Border.all(color: tone.line)), child: Icon(hsIcon(hs(r['iconKey'])), size: 21, color: tone.fg)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2), decoration: BoxDecoration(color: kBrand, borderRadius: BorderRadius.circular(6)), child: Text('#${hs(r['requestNo'])}', style: ts(10, weight: FontWeight.w800, color: Colors.white))),
                const SizedBox(width: 6),
                Expanded(child: Text(hsT(r, 'serviceEn', 'serviceTa'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, weight: FontWeight.w800))),
              ]),
              const SizedBox(height: 4),
              Row(children: [const Icon(Icons.how_to_reg_rounded, size: 14, color: Color(0xFF047857)), const SizedBox(width: 4), Expanded(child: Text(hsT(r, 'techNameEn', 'techNameTa'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13.5, weight: FontWeight.w800, color: const Color(0xFF047857))))]),
              const SizedBox(height: 3),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Padding(padding: EdgeInsets.only(top: 2), child: Icon(Icons.location_on_rounded, size: 12, color: kBrand)), const SizedBox(width: 3), Expanded(child: Text(hsT(r, 'techAddressEn', 'techAddressTa'), style: ts(11, weight: FontWeight.w600, color: const Color(0xFF475569), height: 1.3)))]),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF6EE7B7))),
            child: Row(mainAxisSize: MainAxisSize.min, children: [Container(width: 7, height: 7, decoration: const BoxDecoration(color: Color(0xFF10B981), shape: BoxShape.circle)), const SizedBox(width: 6), Text(_statusBadge(hs(r['status'])), style: ts(10.5, weight: FontWeight.w800, color: const Color(0xFF047857)))]),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(color: kHsBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE0F2FE))),
          child: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.schedule_rounded, size: 13, color: kBrandDark), const SizedBox(width: 4), Text('${app.tr('Slot', 'நேரம்')}: ${hsSlotName(hs(r['slotId']))} ${hsSlotTime(_settings, hs(r['slotId']))}', style: ts(11, weight: FontWeight.w800, color: kBrandDark))]),
            if (issue.isNotEmpty) Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFBAE6FD))), child: Text('• $issue', style: ts(10, weight: FontWeight.w700, color: const Color(0xFF334155)))),
          ]),
        ),
        const SizedBox(height: 12),
        _tracker(step),
        if (hs(r['adminNote']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('📝 ${hs(r['adminNote'])}', style: ts(11, weight: FontWeight.w600, color: const Color(0xFF475569)))),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(flex: 3, child: _act(app.tr('Call Technician', 'பணியாளரை அழை'), Icons.phone_in_talk_rounded, kBrand, Colors.white, () => hsCall(hs(r['techPhone'])))),
          if (canCancel) ...[
            const SizedBox(width: 10),
            Expanded(flex: 2, child: _act(app.tr('Cancel', 'ரத்து செய்'), Icons.close_rounded, const Color(0xFFFFF1F2), const Color(0xFFBE123C), () => _cancel(r), line: const Color(0xFFFECDD3))),
          ],
        ]),
      ]),
    );
  }

  Widget _act(String label, IconData icon, Color bg, Color fg, VoidCallback f, {Color? line}) => GestureDetector(
        onTap: f,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16), border: line == null ? null : Border.all(color: line)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, size: 15, color: fg), const SizedBox(width: 6), Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, weight: FontWeight.w800, color: fg)))]),
        ),
      );

  Widget _historyCard(Map<String, dynamic> r) {
    final done = hs(r['status']) == 'Completed';
    final cat = _cats.where((c) => (c['categoryId'] as num?)?.toInt() == (r['categoryId'] as num?)?.toInt()).toList();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFBAE6FD)), boxShadow: kSoftShadow),
      child: Column(children: [
        Row(children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(14)), child: Icon(hsIcon(hs(r['iconKey'])), size: 19, color: const Color(0xFF475569))),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('#${hs(r['requestNo'])} • ${hsT(r, 'serviceEn', 'serviceTa')}', style: ts(11, weight: FontWeight.w700, color: kMuted)), Text(hsT(r, 'techNameEn', 'techNameTa'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14, weight: FontWeight.w800))])),
          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: done ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2), borderRadius: BorderRadius.circular(20)), child: Text(done ? '✓ ${app.tr('Completed', 'முடிந்தது')}' : app.tr('Cancelled', 'ரத்து'), style: ts(10.5, weight: FontWeight.w800, color: done ? const Color(0xFF047857) : kRed))),
        ]),
        if (cat.isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _act(app.tr('Book again', 'மீண்டும் புக் செய்'), Icons.replay_rounded, kHsBg, kBrandDark, () => _openService(cat.first), line: const Color(0xFFBAE6FD))),
            const SizedBox(width: 10),
            Expanded(child: _act(app.tr('Call', 'அழை'), Icons.phone_rounded, const Color(0xFFECFDF5), const Color(0xFF047857), () => hsCall(hs(r['techPhone'])), line: const Color(0xFFA7F3D0))),
          ]),
        ],
      ]),
    );
  }

  // ---------- my bookings tab ----------
  Widget _bookingsTab() {
    if (!auth.loggedIn) {
      return ListView(padding: const EdgeInsets.all(28), children: [
        const SizedBox(height: 70),
        const Center(child: Text('🛠️', style: TextStyle(fontSize: 44))),
        const SizedBox(height: 8),
        Text(app.tr('Login to see your service requests', 'சேவை கோரிக்கைகளை பார்க்க உள்நுழையவும்'), textAlign: TextAlign.center, style: ts(14, weight: FontWeight.w800)),
        const SizedBox(height: 14),
        Center(
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: kBrand, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12)),
            onPressed: () async {
              if (await requireLogin(context, whyEn: 'Please login to see your requests.', whyTa: 'கோரிக்கைகளை பார்க்க உள்நுழையவும்.')) _loadMine();
            },
            child: Text(app.tr('Login', 'உள்நுழை'), style: ts(13.5, weight: FontWeight.w800, color: Colors.white)),
          ),
        ),
      ]);
    }
    if (_mine.isEmpty) {
      return ListView(padding: const EdgeInsets.all(28), children: [
        const SizedBox(height: 70),
        const Center(child: Text('🔧', style: TextStyle(fontSize: 44))),
        const SizedBox(height: 8),
        Text(app.tr('No requests yet. Pick a service and book a technician!', 'இன்னும் கோரிக்கைகள் இல்லை. சேவையைத் தேர்ந்தெடுத்து புக் செய்யுங்கள்!'), textAlign: TextAlign.center, style: ts(13, color: kMuted, height: 1.4)),
      ]);
    }
    return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 24), children: [
      for (final r in _mine) Padding(padding: const EdgeInsets.only(bottom: 12), child: r['isOpen'] == true ? _openCard(r) : _historyCard(r)),
    ]);
  }

  // ---------- help tab ----------
  Widget _helpTab() {
    Widget step(String n, String en, String ta) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: 26, height: 26, alignment: Alignment.center, decoration: const BoxDecoration(color: kBrand, shape: BoxShape.circle), child: Text(n, style: ts(12, weight: FontWeight.w800, color: Colors.white))),
            const SizedBox(width: 10),
            Expanded(child: Padding(padding: const EdgeInsets.only(top: 3), child: Text(app.tr(en, ta), style: ts(12.5, weight: FontWeight.w600, height: 1.35)))),
          ]),
        );
    return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 24), children: [
      _helpBanner(),
      const SizedBox(height: 18),
      Text(app.tr('How it works', 'எப்படி வேலை செய்கிறது'), style: ts(16, weight: FontWeight.w800)),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFBAE6FD))),
        child: Column(children: [
          step('1', 'Choose a service and see local technicians with their street and experience.', 'சேவையைத் தேர்ந்தெடுத்து உள்ளூர் பணியாளர்களின் தெரு, அனுபவத்தைப் பாருங்கள்.'),
          step('2', 'Tap Call to talk directly, or Book to pick Morning, Afternoon or Evening.', 'நேரடியாக பேச Call தட்டவும், அல்லது காலை, மதியம், மாலை நேரத்தைத் தேர்வு செய்ய Book தட்டவும்.'),
          step('3', 'Follow the 3 steps: Requested, Callback Done, Technician On Way.', '3 படிகளை பின்தொடருங்கள்: கோரப்பட்டது, கால்பேக் முடிந்தது, பணியாளர் வருகிறார்.'),
          step('4', 'Pay the technician after the work. Inspection fee is waived if you take the service.', 'வேலை முடிந்த பின் பணியாளருக்கு நேரடியாக செலுத்துங்கள். சேவை எடுத்தால் ஆய்வுக் கட்டணம் இல்லை.'),
        ]),
      ),
      const SizedBox(height: 14),
      _guarantee(),
    ]);
  }
}
