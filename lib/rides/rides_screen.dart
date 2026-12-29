import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../bus/bus_api.dart';
import '../new_header.dart';
import '../theme.dart';
import 'rides_submit.dart';

/// Local Rides & Carriers (உள்ளூர் வாகனங்கள்): a call-only directory of auto stands, individual autos, load autos and tri-cycles.
/// Search by area / street / stand, open a stand to see its drivers, tap CALL or copy the number. No login, no booking.

String _s(dynamic v) => (v ?? '').toString();
List<Map<String, dynamic>> _rows(dynamic v) => [for (final x in (v as List<dynamic>? ?? const <dynamic>[])) if (x is Map) Map<String, dynamic>.from(x)];
int? _int(dynamic v) => v is num ? v.toInt() : int.tryParse(_s(v));

/// English or Tamil text of a row (falls back to English when the Tamil one is empty).
String _t(Map<String, dynamic> m, String en, String ta) {
  final t = _s(m[ta]);
  return app.lang == 'ta' && t.isNotEmpty ? t : _s(m[en]);
}

/// "+919842111201" -> "+91 98421 11201"
String _fmtPhone(String p) {
  final d = p.replaceAll(RegExp(r'\s+'), '');
  if (d.length == 13 && d.startsWith('+91')) return '+91 ${d.substring(3, 8)} ${d.substring(8)}';
  return p;
}

String _initials(Map<String, dynamic> c) {
  final given = _s(c['initials']).trim();
  if (given.isNotEmpty) return given;
  final parts = _s(c['nameEn']).trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts[0].substring(0, 1).toUpperCase();
  return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
}

const Color _kRed = Color(0xFFB3261E);
const Color _kCardSoft = Color(0xFFF1F6FC);


class RidesScreen extends StatefulWidget {
  const RidesScreen({super.key});

  @override
  State<RidesScreen> createState() => _RidesScreenState();
}

class _RidesScreenState extends State<RidesScreen> {
  List<Map<String, dynamic>> _stands = [];
  List<Map<String, dynamic>> _contacts = [];
  List<Map<String, dynamic>> _areas = [];
  Map<String, dynamic> _settings = {};
  bool _loading = true;
  String? _err;

  String _cat = 'auto'; // auto / load / tricycle
  String _sub = 'stands'; // stands / individual / all
  String _q = '';
  final Set<int> _open = {};
  bool _openedFirst = false;
  final TextEditingController _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await BusApi.get('/rides/home') as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _stands = _rows(r['stands']);
        _contacts = _rows(r['contacts']);
        _areas = _rows(r['areas']);
        _settings = r['settings'] is Map ? Map<String, dynamic>.from(r['settings'] as Map) : <String, dynamic>{};
        _loading = false;
        _err = null;
        if (!_openedFirst && _stands.isNotEmpty) {
          _openedFirst = true;
          final id = _int(_stands.first['standId']);
          if (id != null) _open.add(id);
        }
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

  // ---------- filtering ----------
  bool _match(List<String> parts) {
    final q = _q.trim().toLowerCase();
    if (q.isEmpty) return true;
    return parts.any((s) => s.toLowerCase().contains(q));
  }

  List<String> _contactParts(Map<String, dynamic> c) => [
        _s(c['nameEn']), _s(c['nameTa']), _s(c['vehicleNo']), _s(c['addressEn']), _s(c['addressTa']),
        _s(c['areaTagEn']), _s(c['areaTagTa']), _s(c['noteEn']), _s(c['noteTa']),
      ];

  /// Stands with the drivers that match the search (a stand that matches shows all its drivers).
  List<Map<String, dynamic>> get _fStands {
    final out = <Map<String, dynamic>>[];
    for (final st in _stands) {
      final id = _int(st['standId']);
      final all = _contacts.where((c) => _s(c['category']) == 'auto' && _int(c['standId']) == id).toList();
      final standHit = _match([_s(st['nameEn']), _s(st['nameTa']), _s(st['areaEn']), _s(st['areaTa']), _s(st['landmarkEn']), _s(st['landmarkTa'])]);
      final drivers = standHit ? all : all.where((c) => _match(_contactParts(c))).toList();
      if (drivers.isEmpty) continue;
      final m = Map<String, dynamic>.from(st);
      m['drivers'] = drivers;
      out.add(m);
    }
    return out;
  }

  List<Map<String, dynamic>> get _fIndividual =>
      _contacts.where((c) => _s(c['category']) == 'auto' && _int(c['standId']) == null && _match(_contactParts(c))).toList();

  List<Map<String, dynamic>> _fCat(String cat) => _contacts.where((c) => _s(c['category']) == cat && _match(_contactParts(c))).toList();

  int get _standDrivers => _fStands.fold<int>(0, (n, s) => n + (s['drivers'] as List).length);

  // ---------- actions ----------
  void _msg(String text) {
    final m = ScaffoldMessenger.of(context);
    m.hideCurrentSnackBar();
    m.showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)));
  }

  Future<void> _call(Map<String, dynamic> c) async {
    final p = _s(c['phone']).replaceAll(RegExp(r'\s+'), '');
    if (p.isEmpty) return;
    final id = _int(c['contactId']);
    if (id != null) {
      BusApi.post('/rides/contacts/$id/called', <String, dynamic>{}).catchError((_) {});
    }
    await launchUrl(Uri.parse('tel:$p'));
  }

  Future<void> _copy(Map<String, dynamic> c) async {
    final p = _fmtPhone(_s(c['phone']));
    await Clipboard.setData(ClipboardData(text: p));
    if (mounted) _msg(app.tr('Copied: $p', 'எண் நகலெடுக்கப்பட்டது: $p'));
  }

  void _setQuery(String v) {
    setState(() => _q = v);
  }

  // ---------- build ----------
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => Scaffold(
        backgroundColor: kNxBg,
        body: Column(
          children: [
            const NxTopBar(),
            Expanded(child: RefreshIndicator(onRefresh: _load, child: _body())),
          ],
        ),
      ),
    );
  }

  Widget _hero() => NxHero(
        eyebrow: app.tr('Local vehicles', 'உள்ளூர் வாகனங்கள்'),
        title: app.tr('Local Rides', 'உள்ளூர் வாகனங்கள்'),
        subtitle: app.tr('Autos, load autos and tri-cycles for trips and goods', 'பயணத்திற்கும் பொருட்களை எடுத்துச் செல்லவும்'),
        place: app.tr('Aruppukottai', 'அருப்புக்கோட்டை'),
        asset: 'rides',
      );

  Widget _body() {
    if (_loading) {
      return ListView(physics: const AlwaysScrollableScrollPhysics(), children: [_hero(), const SizedBox(height: 60), const Center(child: CircularProgressIndicator())]);
    }
    if (_err != null && _contacts.isEmpty && _stands.isEmpty) {
      return ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
        _hero(),
        const SizedBox(height: 40),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 30), child: Text(_err!, textAlign: TextAlign.center, style: ts(14, color: _kRed))),
        const SizedBox(height: 12),
        Center(child: TextButton(onPressed: _load, child: Text(app.tr('Try again', 'மீண்டும் முயற்சி')))),
      ]);
    }
    final stands = _fStands;
    final indiv = _fIndividual;
    final loads = _fCat('load');
    final tris = _fCat('tricycle');
    final autoTotal = _standDrivers + indiv.length;
    final hasQuery = _q.trim().isNotEmpty;

    final children = <Widget>[
      if (_s(_settings['Rides.AllowSubmit']) != '0') _addRow(),
      NxSectionHead(app.tr('Search by area', 'பகுதி வாரியாகத் தேடுங்கள்'), padding: const EdgeInsets.fromLTRB(0, 20, 0, 12)),
      _areaPicker(),
      const SizedBox(height: 10),
      _searchBox(),
      NxSectionHead(app.tr('Choose vehicle', 'வாகனத்தைத் தேர்ந்தெடுக்கவும்')),
      Row(children: [
        _catCard('auto', Icons.electric_rickshaw_rounded, app.tr('Auto', 'ஆட்டோ'), autoTotal, asset: 'rides'),
        const SizedBox(width: 10),
        _catCard('load', Icons.local_shipping_rounded, app.tr('Load Auto', 'லோடு ஆட்டோ'), loads.length),
        const SizedBox(width: 10),
        _catCard('tricycle', Icons.pedal_bike_rounded, app.tr('Tri Cycle', 'முச்சக்கர வண்டி'), tris.length),
      ]),
      const SizedBox(height: 14),
    ];

    int shown = 0;
    if (_cat == 'auto') {
      children.add(_subTabs(stands.length, indiv.length, autoTotal));
      if (_sub == 'stands' || _sub == 'all') {
        if (stands.isNotEmpty) {
          children.add(_sectionHead(app.tr('Auto Stands in Aruppukottai', 'ஆட்டோ நிறுத்தங்கள்'), app.tr('Tap a stand to see its drivers and call.', 'ஓட்டுநர்களைக் காண நிறுத்தத்தைத் தேர்ந்தெடுக்கவும்.')));
          for (final st in stands) {
            children.add(_standCard(st, hasQuery));
          }
          shown += stands.length;
        }
      }
      if (_sub == 'individual' || _sub == 'all') {
        if (indiv.isNotEmpty) {
          children.add(_sectionHead(app.tr('Individual Autos (No Stand)', 'தனிப்பட்ட ஆட்டோக்கள்'), app.tr('Independent on-call auto drivers by street/area', 'தெரு / பகுதி வாரியான தனிப்பட்ட ஓட்டுநர்கள்')));
          for (final c in indiv) {
            children.add(_contactCard(c, individual: true));
          }
          shown += indiv.length;
        }
      }
    } else if (_cat == 'load') {
      if (loads.isNotEmpty) {
        children.add(_sectionHead(app.tr('Load Auto Contacts', 'லோடு ஆட்டோ தொடர்புகள்'), app.tr('Mini-load & goods autos across Aruppukottai', 'அழைக்கவும் அல்லது எண்ணை நகலெடுக்கவும்.')));
        for (final c in loads) {
          children.add(_contactCard(c));
        }
        shown += loads.length;
      }
    } else {
      if (tris.isNotEmpty) {
        children.add(_sectionHead(app.tr('Tri-Cycle Carrier Contacts', 'முச்சக்கர வண்டி தொடர்புகள்'), app.tr('Call or copy the number.', 'அழைக்கவும் அல்லது எண்ணை நகலெடுக்கவும்.')));
        for (final c in tris) {
          children.add(_contactCard(c));
        }
        shown += tris.length;
      }
    }

    if (shown == 0) children.add(_empty());

    final notice = app.lang == 'ta' && _s(_settings['Rides.NoticeTa']).isNotEmpty ? _s(_settings['Rides.NoticeTa']) : _s(_settings['Rides.NoticeEn']);
    if (notice.isNotEmpty) {
      children.add(const SizedBox(height: 6));
      children.add(Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: const Color(0xFFFBF3E4), borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0xFFF0E2C6))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.info_outline_rounded, size: 20, color: kNxGoldDark),
          const SizedBox(width: 10),
          Expanded(child: Text(notice, style: ts(13.5, color: const Color(0xFF6B4F1D), height: 1.4))),
        ]),
      ));
    }
    children.add(Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Text(app.tr('Tap Call to dial directly. You can copy the number in one tap.', 'நேரடியாக அழைக்க "அழை" தட்டவும். எண்ணையும் நகலெடுக்கலாம்.'), style: ts(13, color: kNxMuted, height: 1.4)),
    ));

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 30),
      children: [
        _hero(),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
      ],
    );
  }

  // ---------- add / my numbers ----------
  Widget _btn(String label, IconData icon, bool primary, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: Ink(
        height: 58,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: primary ? const LinearGradient(colors: [Color(0xFF2B7BAE), Color(0xFF1B4F80)]) : null,
          color: primary ? null : Colors.white,
          border: primary ? null : Border.all(color: kNxBorder, width: 1.5),
          boxShadow: primary ? const [BoxShadow(color: Color(0x401D5282), blurRadius: 10, offset: Offset(0, 4))] : null,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 23, color: primary ? Colors.white : kNxNavy),
              const SizedBox(width: 8),
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(16, weight: FontWeight.w800, color: primary ? Colors.white : kNxNavy))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _addRow() {
    return Row(children: [
      Expanded(
        flex: 11,
        child: _btn(app.tr('Add number', 'எண்ணைச் சேர்க்க'), Icons.person_add_alt_1_rounded, true, () async {
          final sent = await openAddRide(context, _stands);
          if (sent && mounted) _load();
        }),
      ),
      const SizedBox(width: 12),
      Expanded(flex: 10, child: _btn(app.tr('My numbers', 'எனது எண்கள்'), Icons.fact_check_outlined, false, () => openMyRides(context, _stands))),
    ]);
  }

  // ---------- area + search ----------
  String get _areaLabel {
    final cur = _q.trim().toLowerCase();
    if (cur.isEmpty) return app.tr('All areas', 'அனைத்துப் பகுதிகள்');
    for (final a in _areas) {
      if (_s(a['searchKey']).toLowerCase() == cur) return _t(a, 'labelEn', 'labelTa');
    }
    return _q.trim();
  }

  void _pickArea(String key) {
    _search.text = key;
    _search.selection = TextSelection.collapsed(offset: key.length);
    _setQuery(key);
  }

  Future<void> _openAreaSheet() async {
    final cur = _q.trim().toLowerCase();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) {
        Widget item(String label, String key) {
          final on = key.toLowerCase() == cur;
          return InkWell(
            onTap: () {
              Navigator.pop(ctx);
              _pickArea(key);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: kNxSoft, borderRadius: BorderRadius.circular(14)),
                  child: const Icon(Icons.location_on_outlined, color: kNxNavy),
                ),
                const SizedBox(width: 14),
                Expanded(child: Text(label, style: ts(16.5, weight: FontWeight.w700, color: kNxInk))),
                Icon(on ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded, color: on ? kNxNavy : kNxBorder, size: 26),
              ]),
            ),
          );
        }

        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.75),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: 14),
              children: [
                Center(child: Container(margin: const EdgeInsets.only(top: 10), width: 44, height: 4, decoration: BoxDecoration(color: kNxBorder, borderRadius: BorderRadius.circular(2)))),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                  child: Text(app.tr('Choose an area', 'பகுதியைத் தேர்வு செய்யுங்கள்'), style: ts(20, weight: FontWeight.w800, color: kNxInk)),
                ),
                item(app.tr('All areas', 'அனைத்துப் பகுதிகள்'), ''),
                for (final a in _areas) item(_t(a, 'labelEn', 'labelTa'), _s(a['searchKey'])),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _areaPicker() {
    return GestureDetector(
      onTap: _openAreaSheet,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: kNxBorder, width: 1.4)),
        child: Row(children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: kNxSoft, borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.location_on_outlined, color: kNxNavy),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(app.tr('Area', 'பகுதி'), style: ts(13, color: kNxMuted, weight: FontWeight.w600)),
              Text(_areaLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(16.5, weight: FontWeight.w700, color: kNxInk)),
            ]),
          ),
          const Icon(Icons.keyboard_arrow_down_rounded, color: kNxNavy, size: 28),
        ]),
      ),
    );
  }

  Widget _searchBox() {
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: kNxBorder, width: 1.4)),
      child: TextField(
        controller: _search,
        onChanged: _setQuery,
        textInputAction: TextInputAction.search,
        style: ts(16, color: kNxInk),
        decoration: InputDecoration(
          border: InputBorder.none,
          hintText: app.tr('Area, stand or street', 'பகுதி, நிறுத்தம் அல்லது தெரு'),
          hintStyle: ts(16, color: kNxMuted),
          prefixIcon: const Icon(Icons.search_rounded, color: kNxNavy),
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
          suffixIcon: _q.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20, color: kNxMuted),
                  onPressed: () {
                    _search.clear();
                    _setQuery('');
                  },
                ),
        ),
      ),
    );
  }

  // ---------- vehicle type + sub tabs ----------
  Widget _catCard(String id, IconData icon, String label, int count, {String? asset}) {
    final on = _cat == id;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _cat = id),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            color: on ? kNxSoft : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: on ? kNxNavy : kNxBorder, width: on ? 1.8 : 1.4),
          ),
          child: Column(children: [
            SizedBox(
              height: 38,
              child: asset != null
                  ? Image.asset('assets/icons/home/$asset.webp', height: 38, fit: BoxFit.contain, errorBuilder: (c, e, s) => Icon(icon, size: 32, color: kNxNavy))
                  : Icon(icon, size: 32, color: kNxNavy),
            ),
            const SizedBox(height: 6),
            Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: ts(14, weight: FontWeight.w700, color: kNxInk, height: 1.15)),
            const SizedBox(height: 3),
            Text('$count', style: ts(14, weight: FontWeight.w800, color: kNxGoldDark)),
          ]),
        ),
      ),
    );
  }

  Widget _subTabs(int stands, int indiv, int all) {
    Widget tab(String id, String label, int n) {
      return Padding(padding: const EdgeInsets.only(right: 8), child: NxChip('$label ($n)', selected: _sub == id, onTap: () => setState(() => _sub = id)));
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        tab('stands', app.tr('Auto Stands', 'ஆட்டோ நிறுத்தங்கள்'), stands),
        tab('individual', app.tr('Individual Autos', 'தனி ஆட்டோக்கள்'), indiv),
        tab('all', app.tr('All Autos', 'அனைத்து ஆட்டோ'), all),
      ]),
    );
  }

  Widget _sectionHead(String title, String sub) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      NxSectionHead(title),
      Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(sub, style: ts(13.5, color: kNxMuted, height: 1.35))),
    ]);
  }

  // ---------- cards ----------
  Widget _avatar(Map<String, dynamic> c) {
    return Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF2B7BAE), Color(0xFF1B4F80)], begin: Alignment.topLeft, end: Alignment.bottomRight), borderRadius: BorderRadius.circular(16)),
      child: Text(_initials(c), style: ts(16, weight: FontWeight.w800, color: Colors.white)),
    );
  }

  Widget _line(IconData icon, String text, {Color? color}) {
    if (text.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: 16, color: color ?? kNxMuted)),
        const SizedBox(width: 7),
        Expanded(child: Text(text, style: ts(14, color: color ?? kNxMuted, height: 1.35))),
      ]),
    );
  }

  Widget _callRow(Map<String, dynamic> c) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(children: [
        Expanded(
          flex: 6,
          child: Material(
            color: Colors.transparent,
            child: Ink(
              height: 50,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: const LinearGradient(colors: [Color(0xFF2B7BAE), Color(0xFF1B4F80)])),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => _call(c),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.call_rounded, size: 20, color: Colors.white),
                  const SizedBox(width: 8),
                  Text(app.tr('Call', 'அழை'), style: ts(16, weight: FontWeight.w800, color: Colors.white)),
                ]),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 6,
          child: Material(
            color: Colors.transparent,
            child: Ink(
              height: 50,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), color: Colors.white, border: Border.all(color: kNxBorder, width: 1.5)),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => _copy(c),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.copy_rounded, size: 18, color: kNxNavy),
                  const SizedBox(width: 8),
                  Text(app.tr('Copy', 'நகலெடு'), style: ts(16, weight: FontWeight.w800, color: kNxNavy)),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _vehicleBadge(String no) {
    if (no.trim().isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: kNxSoft, borderRadius: BorderRadius.circular(10)),
      child: Text(no, style: ts(12.5, weight: FontWeight.w700, color: kNxNavy)),
    );
  }

  /// One driver / carrier. [individual] = an auto without a stand (shows the "No Stand" badge).
  Widget _contactCard(Map<String, dynamic> c, {bool individual = false, bool inStand = false}) {
    final address = _t(c, 'addressEn', 'addressTa');
    final areaTag = _t(c, 'areaTagEn', 'areaTagTa');
    final note = _t(c, 'noteEn', 'noteTa');
    final phone = _fmtPhone(_s(c['phone']));
    final body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _avatar(c),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_t(c, 'nameEn', 'nameTa'), style: ts(17, weight: FontWeight.w800, color: kNxInk, height: 1.2)),
            _vehicleBadge(_s(c['vehicleNo'])),
          ]),
        ),
      ]),
      if (individual)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: const Color(0xFFFBF3E4), borderRadius: BorderRadius.circular(10)),
              child: Text(app.tr('No stand • On call', 'நிறுத்தம் இல்லை • அழைப்பு'), style: ts(12, weight: FontWeight.w700, color: kNxGoldDark)),
            ),
          ),
        ),
      _line(Icons.near_me_outlined, areaTag.isNotEmpty ? areaTag : address),
      if (areaTag.isNotEmpty) _line(Icons.place_outlined, address),
      _line(Icons.info_outline_rounded, note),
      _line(Icons.call_outlined, phone, color: kNxInk),
      _callRow(c),
    ]);
    return Container(
      margin: EdgeInsets.only(bottom: inStand ? 0 : 12, top: inStand ? 10 : 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: _kCardSoft, borderRadius: BorderRadius.circular(24), border: Border.all(color: kNxBorder, width: 1.3)),
      child: body,
    );
  }

  Widget _standCard(Map<String, dynamic> st, bool forceOpen) {
    final id = _int(st['standId']) ?? 0;
    final open = forceOpen || _open.contains(id);
    final drivers = (st['drivers'] as List).cast<Map<String, dynamic>>();
    final landmark = _t(st, 'landmarkEn', 'landmarkTa');
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(color: open ? kNxSoft : Colors.white, borderRadius: BorderRadius.circular(26), border: Border.all(color: open ? kNxNavy.withAlpha(90) : kNxBorder, width: 1.4)),
      child: Column(children: [
        InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: () => setState(() {
            if (_open.contains(id)) {
              _open.remove(id);
            } else {
              _open.add(id);
            }
          }),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              SizedBox(
                width: 46,
                child: Image.asset('assets/icons/home/rides.webp', width: 44, height: 44, fit: BoxFit.contain, errorBuilder: (c, e, s) => const Icon(Icons.local_taxi_rounded, color: kNxNavy, size: 30)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_t(st, 'nameEn', 'nameTa'), style: ts(17, weight: FontWeight.w800, color: kNxInk, height: 1.2)),
                  _line(Icons.place_outlined, _t(st, 'areaEn', 'areaTa')),
                  _line(Icons.flag_outlined, landmark),
                  const SizedBox(height: 6),
                  Text('${drivers.length} ${app.tr('Drivers', 'ஓட்டுநர்கள்')}', style: ts(13.5, weight: FontWeight.w700, color: kNxGoldDark)),
                ]),
              ),
              Icon(open ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, color: kNxNavy, size: 28),
            ]),
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 14),
            child: Column(children: [for (final d in drivers) _contactCard(d, inStand: true)]),
          ),
      ]),
    );
  }

  Widget _empty() {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26), border: Border.all(color: kNxBorder, width: 1.4)),
      child: Column(children: [
        const Icon(Icons.search_off_rounded, size: 42, color: kNxNavy),
        const SizedBox(height: 8),
        Text(app.tr('No matching rides or contacts found', 'பொருத்தமான வாகனத் தொடர்புகள் இல்லை'), textAlign: TextAlign.center, style: ts(16, weight: FontWeight.w800, color: kNxInk)),
        const SizedBox(height: 4),
        Text(app.tr('Try another area name like Gandhi Nagar, Bus Stand, SBK, or Palayampatti.', 'காந்தி நகர், பஸ் ஸ்டாண்ட், SBK அல்லது பாளையம்பட்டி போன்ற பகுதியை முயற்சிக்கவும்.'), textAlign: TextAlign.center, style: ts(13.5, color: kNxMuted, height: 1.4)),
        if (_q.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          TextButton(
            onPressed: () {
              _search.clear();
              _setQuery('');
            },
            child: Text(app.tr('Reset area filter', 'தேடலை மீட்டமை')),
          ),
        ],
      ]),
    );
  }
}
