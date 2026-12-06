import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../bus/bus_api.dart';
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

const Color _kBg = Color(0xFFF0F9FF);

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
            Expanded(child: RefreshIndicator(onRefresh: _load, child: _body(pc))),
          ]),
        ),
      ),
    );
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
            decoration: BoxDecoration(color: _kBg, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFBAE6FD))),
            child: Icon(Icons.arrow_back_rounded, size: 19, color: pc),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('I ❤️ APK • ${app.tr('Aruppukottai', 'அருப்புக்கோட்டை')}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(10.5, weight: FontWeight.w800, color: pc)),
            Text(app.tr('Local Rides & Carriers', 'உள்ளூர் வாகனங்கள்'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(18, weight: FontWeight.w800)),
          ]),
        ),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFBAE6FD))),
          child: Row(children: [langBtn('ta', 'தமிழ்', ta), langBtn('en', 'English', !ta)]),
        ),
      ]),
    );
  }

  Widget _body(Color pc) {
    if (_loading) return ListView(children: const [SizedBox(height: 200), Center(child: CircularProgressIndicator())]);
    if (_err != null && _contacts.isEmpty && _stands.isEmpty) {
      return ListView(padding: const EdgeInsets.all(30), children: [
        const SizedBox(height: 100),
        Text(_err!, textAlign: TextAlign.center, style: ts(13, color: kRed)),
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
      if (_s(_settings['Rides.AllowSubmit']) != '0') _addCard(pc),
      _searchBox(pc),
      const SizedBox(height: 10),
      _areaChips(pc),
      const SizedBox(height: 16),
      Text(app.tr('Select Vehicle Type', 'வாகன வகையைத் தேர்ந்தெடுக்கவும்'), style: ts(13.5, weight: FontWeight.w800)),
      const SizedBox(height: 8),
      Row(children: [
        _catCard(pc, 'auto', Icons.electric_rickshaw_rounded, app.tr('Auto', 'ஆட்டோ'), autoTotal),
        const SizedBox(width: 8),
        _catCard(pc, 'load', Icons.local_shipping_rounded, app.tr('Load Auto', 'லோடு ஆட்டோ'), loads.length),
        const SizedBox(width: 8),
        _catCard(pc, 'tricycle', Icons.pedal_bike_rounded, app.tr('Tri Cycle', 'முச்சக்கர வண்டி'), tris.length),
      ]),
      const SizedBox(height: 14),
    ];

    int shown = 0;
    if (_cat == 'auto') {
      children.add(_subTabs(pc, stands.length, indiv.length, autoTotal));
      children.add(const SizedBox(height: 12));
      if (_sub == 'stands' || _sub == 'all') {
        if (stands.isNotEmpty) {
          children.add(_sectionHead(pc, app.tr('Auto Stands in Aruppukottai', 'அருப்புக்கோட்டை ஆட்டோ ஸ்டாண்டுகள்'), app.tr('Tap a stand to view & call its drivers easily', 'ஸ்டாண்டைத் தட்டி ஓட்டுநர்களின் விவரம் & அழைப்பைப் பாருங்கள்')));
          for (final st in stands) {
            children.add(_standCard(pc, st, hasQuery));
          }
          shown += stands.length;
        }
      }
      if (_sub == 'individual' || _sub == 'all') {
        if (indiv.isNotEmpty) {
          children.add(_sectionHead(pc, app.tr('Individual Autos (No Stand)', 'தனிப்பட்ட ஆட்டோக்கள் (ஸ்டாண்ட் இல்லாதவை)'), app.tr('Independent on-call auto drivers by street/area', 'தெரு / பகுதி வாரியான தனிப்பட்ட ஆட்டோ ஓட்டுநர்கள்')));
          for (final c in indiv) {
            children.add(_contactCard(pc, c, individual: true));
          }
          shown += indiv.length;
        }
      }
    } else if (_cat == 'load') {
      if (loads.isNotEmpty) {
        children.add(_sectionHead(pc, app.tr('Load Auto Contacts', 'லோடு ஆட்டோ தொடர்புகள்'), app.tr('Mini-load & goods autos across Aruppukottai', 'அருப்புக்கோட்டை சரக்கு & மினி லோடு ஆட்டோக்கள்')));
        for (final c in loads) {
          children.add(_contactCard(pc, c));
        }
        shown += loads.length;
      }
    } else {
      if (tris.isNotEmpty) {
        children.add(_sectionHead(pc, app.tr('Tri-Cycle Carrier Contacts', 'முச்சக்கர வண்டி தொடர்புகள்'), app.tr('Local pedal-cart & narrow-lane carriers', 'உள்ளூர் சரக்கு & குறுகிய தெரு வண்டிகள்')));
        for (final c in tris) {
          children.add(_contactCard(pc, c));
        }
        shown += tris.length;
      }
    }

    if (shown == 0) children.add(_empty(pc));


    final notice = app.lang == 'ta' && _s(_settings['Rides.NoticeTa']).isNotEmpty ? _s(_settings['Rides.NoticeTa']) : _s(_settings['Rides.NoticeEn']);
    if (notice.isNotEmpty) {
      children.add(const SizedBox(height: 6));
      children.add(Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFBAE6FD))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline_rounded, size: 17, color: pc),
          const SizedBox(width: 8),
          Expanded(child: Text(notice, style: ts(11.5, color: kMuted, height: 1.4))),
        ]),
      ));
    }
    children.add(const SizedBox(height: 4));
    children.add(Center(child: Text(app.tr('Tap Call to dial directly • Copy the number in 1 tap', 'நேரடியாக அழைக்க Call தட்டவும் • எண்ணை நகலெடுக்கலாம்'), textAlign: TextAlign.center, style: ts(10.5, color: kMuted))));

    return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 14, 16, 28), children: children);
  }

  // ---------- add your number (top of the page, blinking) ----------
  Widget _addCard(Color pc) {
    return _BlinkAddBar(
      color: pc,
      onAdd: () async {
        final sent = await openAddRide(context, _stands);
        if (sent && mounted) _load();
      },
      onMine: () => openMyRides(context, _stands),
    );
  }

  // ---------- search ----------
  Widget _searchBox(Color pc) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(app.tr('Search by Area, Stand or Street', 'பகுதி, ஸ்டாண்ட் அல்லது தெரு பெயரால் தேடுக'), style: ts(12, weight: FontWeight.w700, color: kMuted)),
      const SizedBox(height: 6),
      Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFBAE6FD))),
        child: TextField(
          controller: _search,
          onChanged: _setQuery,
          textInputAction: TextInputAction.search,
          style: ts(14, weight: FontWeight.w600),
          decoration: InputDecoration(
            border: InputBorder.none,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            hintText: app.tr('Type area e.g. Gandhi Nagar, Bus Stand, SBK...', 'எ.கா. காந்தி நகர், பஸ் ஸ்டாண்ட், SBK...'),
            hintStyle: ts(13, color: kMuted),
            prefixIcon: Icon(Icons.search_rounded, color: pc),
            suffixIcon: _q.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () {
                      _search.clear();
                      _setQuery('');
                    },
                  ),
          ),
        ),
      ),
    ]);
  }

  Widget _areaChips(Color pc) {
    final cur = _q.trim().toLowerCase();
    Widget chip(String label, String key) {
      final on = key.toLowerCase() == cur;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: GestureDetector(
          onTap: () {
            _search.text = key;
            _search.selection = TextSelection.collapsed(offset: key.length);
            _setQuery(key);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
            decoration: BoxDecoration(color: on ? pc : Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: on ? pc : const Color(0xFFBAE6FD))),
            child: Text(label, style: ts(12, weight: FontWeight.w700, color: on ? Colors.white : kInk)),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        chip(app.tr('All Areas', 'அனைத்து பகுதி'), ''),
        for (final a in _areas) chip(_t(a, 'labelEn', 'labelTa'), _s(a['searchKey'])),
      ]),
    );
  }

  // ---------- vehicle type + sub tabs ----------
  Widget _catCard(Color pc, String id, IconData icon, String label, int count) {
    final on = _cat == id;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _cat = id),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            color: on ? pc : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: on ? pc : const Color(0xFFBAE6FD)),
          ),
          child: Column(children: [
            Icon(icon, size: 26, color: on ? Colors.white : pc),
            const SizedBox(height: 5),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: ts(12, weight: FontWeight.w800, color: on ? Colors.white : kInk)),
            const SizedBox(height: 3),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 1),
              decoration: BoxDecoration(color: on ? Colors.white.withAlpha(60) : _kBg, borderRadius: BorderRadius.circular(10)),
              child: Text('$count', style: ts(11, weight: FontWeight.w800, color: on ? Colors.white : pc)),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _subTabs(Color pc, int stands, int indiv, int all) {
    Widget tab(String id, String label, int n) {
      final on = _sub == id;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: GestureDetector(
          onTap: () => setState(() => _sub = id),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
            decoration: BoxDecoration(color: on ? pc.withAlpha(30) : Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: on ? pc : const Color(0xFFBAE6FD))),
            child: Text('$label ($n)', style: ts(12, weight: FontWeight.w800, color: on ? pc : kMuted)),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        tab('stands', app.tr('Auto Stands', 'ஆட்டோ ஸ்டாண்ட்'), stands),
        tab('individual', app.tr('Individual Autos', 'தனிப்பட்ட ஆட்டோ'), indiv),
        tab('all', app.tr('All Autos', 'அனைத்து ஆட்டோ'), all),
      ]),
    );
  }

  Widget _sectionHead(Color pc, String title, String sub) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 4, 2, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: ts(15, weight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(sub, style: ts(11.5, color: kMuted)),
      ]),
    );
  }

  // ---------- cards ----------
  Widget _avatar(Map<String, dynamic> c, Color pc) {
    final id = _int(c['contactId']) ?? 0;
    final shades = <Color>[pc, Color.alphaBlend(Colors.black.withAlpha(40), pc), Color.alphaBlend(Colors.black.withAlpha(80), pc)];
    final dark = shades[id.abs() % shades.length];
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(gradient: LinearGradient(colors: [pc, dark], begin: Alignment.topLeft, end: Alignment.bottomRight), borderRadius: BorderRadius.circular(14)),
      child: Text(_initials(c), style: ts(14, weight: FontWeight.w800, color: Colors.white)),
    );
  }

  Widget _line(IconData icon, String text, {Color? color}) {
    if (text.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icon, size: 13, color: color ?? kMuted)),
        const SizedBox(width: 5),
        Expanded(child: Text(text, style: ts(11.5, color: color ?? kMuted, height: 1.35))),
      ]),
    );
  }

  Widget _callRow(Color pc, Map<String, dynamic> c) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(children: [
        Expanded(
          child: GestureDetector(
            onTap: () => _call(c),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(color: pc, borderRadius: BorderRadius.circular(12)),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.call_rounded, size: 16, color: Colors.white),
                const SizedBox(width: 6),
                Flexible(child: Text('${app.tr('Call', 'அழை')}  ${_fmtPhone(_s(c['phone']))}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, weight: FontWeight.w800, color: Colors.white))),
              ]),
            ),
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: () => _copy(c),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: pc)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.copy_rounded, size: 15, color: pc),
              const SizedBox(width: 5),
              Text(app.tr('Copy', 'நகலெடு'), style: ts(12, weight: FontWeight.w800, color: pc)),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _vehicleBadge(Color pc, String no) {
    if (no.trim().isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 3),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: pc.withAlpha(24), borderRadius: BorderRadius.circular(7)),
      child: Text(no, style: ts(10.5, weight: FontWeight.w800, color: pc)),
    );
  }

  /// One driver / carrier. [individual] = an auto without a stand (shows the "No Stand" badge).
  Widget _contactCard(Color pc, Map<String, dynamic> c, {bool individual = false, bool inStand = false}) {
    final address = _t(c, 'addressEn', 'addressTa');
    final areaTag = _t(c, 'areaTagEn', 'areaTagTa');
    final note = _t(c, 'noteEn', 'noteTa');
    final body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _avatar(c, pc),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_t(c, 'nameEn', 'nameTa'), style: ts(14, weight: FontWeight.w800)),
            _vehicleBadge(pc, _s(c['vehicleNo'])),
          ]),
        ),
        if (individual)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(8)),
            child: Text(app.tr('No Stand • On-Call', 'ஸ்டாண்ட் இல்லை • அழைப்பு'), style: ts(9.5, weight: FontWeight.w800, color: const Color(0xFFB45309))),
          ),
      ]),
      _line(Icons.place_rounded, address),
      _line(Icons.near_me_rounded, areaTag, color: pc),
      _line(Icons.info_outline_rounded, note),
      _callRow(pc, c),
    ]);
    if (inStand) {
      return Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: _kBg, borderRadius: BorderRadius.circular(14)),
        child: body,
      );
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE0F2FE))),
      child: body,
    );
  }

  Widget _standCard(Color pc, Map<String, dynamic> st, bool forceOpen) {
    final id = _int(st['standId']) ?? 0;
    final open = forceOpen || _open.contains(id);
    final drivers = (st['drivers'] as List).cast<Map<String, dynamic>>();
    final landmark = _t(st, 'landmarkEn', 'landmarkTa');
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: open ? pc : const Color(0xFFE0F2FE))),
      child: Column(children: [
        InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => setState(() {
            if (_open.contains(id)) {
              _open.remove(id);
            } else {
              _open.add(id);
            }
          }),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: pc.withAlpha(26), borderRadius: BorderRadius.circular(14)),
                child: Icon(Icons.local_taxi_rounded, color: pc, size: 24),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_t(st, 'nameEn', 'nameTa'), style: ts(14, weight: FontWeight.w800)),
                  _line(Icons.place_rounded, _t(st, 'areaEn', 'areaTa')),
                  _line(Icons.flag_rounded, landmark, color: pc),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: _kBg, borderRadius: BorderRadius.circular(8)),
                    child: Text('${drivers.length} ${app.tr('Drivers', 'ஓட்டுநர்கள்')}', style: ts(10.5, weight: FontWeight.w800, color: pc)),
                  ),
                ]),
              ),
              Icon(open ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, color: kMuted),
            ]),
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
            child: Column(children: [for (final d in drivers) _contactCard(pc, d, inStand: true)]),
          ),
      ]),
    );
  }

  Widget _empty(Color pc) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE0F2FE))),
      child: Column(children: [
        Icon(Icons.search_off_rounded, size: 40, color: pc),
        const SizedBox(height: 8),
        Text(app.tr('No matching rides or contacts found', 'பொருத்தமான வாகனத் தொடர்புகள் இல்லை'), textAlign: TextAlign.center, style: ts(14, weight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(app.tr('Try another area name like Gandhi Nagar, Bus Stand, SBK, or Palayampatti.', 'காந்தி நகர், பஸ் ஸ்டாண்ட், SBK அல்லது பாளையம்பட்டி போன்ற பகுதியை முயற்சிக்கவும்.'), textAlign: TextAlign.center, style: ts(11.5, color: kMuted, height: 1.4)),
        if (_q.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          TextButton(
            onPressed: () {
              _search.clear();
              _setQuery('');
            },
            child: Text(app.tr('Reset Area Filter', 'தேடலை மீட்டமை')),
          ),
        ],
      ]),
    );
  }
}

/// "Add your number" bar at the top: the button and the glow blink slowly so people notice it.
class _BlinkAddBar extends StatefulWidget {
  final Color color;
  final VoidCallback onAdd;
  final VoidCallback onMine;

  const _BlinkAddBar({required this.color, required this.onAdd, required this.onMine});

  @override
  State<_BlinkAddBar> createState() => _BlinkAddBarState();
}

class _BlinkAddBarState extends State<_BlinkAddBar> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pc = widget.color;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_c.value);
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: pc.withAlpha(90 + (140 * t).round()), width: 1.5),
            boxShadow: [BoxShadow(color: pc.withAlpha((30 + 70 * t).round()), blurRadius: 6 + 10 * t, spreadRadius: 0.5 + 1.5 * t)],
          ),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: pc.withAlpha(26), borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.add_call, color: pc, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(app.tr('Driver / carrier? Add your number', 'ஓட்டுநரா? உங்கள் எண்ணைச் சேர்க்கவும்'), style: ts(12.5, weight: FontWeight.w800)),
                const SizedBox(height: 2),
                GestureDetector(
                  onTap: widget.onMine,
                  child: Text(app.tr('My numbers', 'என் எண்கள்'), style: ts(11.5, weight: FontWeight.w800, color: pc)),
                ),
              ]),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: widget.onAdd,
              child: Opacity(
                opacity: 0.65 + 0.35 * (1 - t),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(color: pc, borderRadius: BorderRadius.circular(12)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.add_rounded, size: 16, color: Colors.white),
                    const SizedBox(width: 3),
                    Text(app.tr('Add', 'சேர்'), style: ts(12.5, weight: FontWeight.w800, color: Colors.white)),
                  ]),
                ),
              ),
            ),
          ]),
        );
      },
    );
  }
}
