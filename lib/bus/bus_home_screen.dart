import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets.dart';
import 'bus_models.dart';
import 'bus_repo.dart';
import 'bus_submit_screens.dart';
import 'bus_results_screen.dart';
import '../font_test.dart';
import '../new_header.dart';
import 'bus_widgets.dart';
import 'departures_screen.dart';
import 'notices_screen.dart';
import 'place_picker_screen.dart';

/// Bus Timings home: From / To / optional Via, date, and search.
class BusHomeScreen extends StatefulWidget {
  const BusHomeScreen({super.key});

  @override
  State<BusHomeScreen> createState() => _BusHomeScreenState();
}

class _BusHomeScreenState extends State<BusHomeScreen> {
  int? _fromId;
  int? _toId;
  int? _viaId;
  DateTime _date = dayOnly(DateTime.now());

  @override
  void initState() {
    super.initState();
    _fromId = int.tryParse(app.getString('bus.lastFrom') ?? '');
    _toId = int.tryParse(app.getString('bus.lastTo') ?? '');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      repo.logEvent('open_bus');
      repo.autoSync();
    });
  }

  int get _maxDays => int.tryParse(repo.settings['Bus.SearchDaysAhead'] ?? '') ?? 14;

  /// Aruppukottai is the natural starting point for most people.
  void _ensureDefaults() {
    if (_fromId == null || repo.places[_fromId!] == null) {
      _fromId = repo.placeByName('Aruppukottai')?.id;
    }
    if (_toId != null && repo.places[_toId!] == null) _toId = null;
    if (_viaId != null && repo.places[_viaId!] == null) _viaId = null;
  }

  Future<Place?> _pick(String title) {
    return Navigator.push<Place>(
      context,
      MaterialPageRoute(builder: (_) => PlacePickerScreen(title: title)),
    );
  }

  Future<void> _pickFrom() async {
    final p = await _pick(app.tr('From', 'எங்கிருந்து'));
    if (p != null) setState(() => _fromId = p.id);
  }

  Future<void> _pickTo() async {
    final p = await _pick(app.tr('To', 'எங்கு'));
    if (p != null) setState(() => _toId = p.id);
  }

  Future<void> _pickVia() async {
    final p = await _pick(app.tr('Via (optional)', 'வழி (விருப்பம்)'));
    if (p != null) setState(() => _viaId = p.id);
  }

  void _swap() {
    setState(() {
      final t = _fromId;
      _fromId = _toId;
      _toId = t;
    });
  }

  Future<void> _pickDate() async {
    final today = dayOnly(DateTime.now());
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: today,
      lastDate: today.add(Duration(days: _maxDays)),
    );
    if (d != null) setState(() => _date = dayOnly(d));
  }

  void _search() {
    final from = _fromId;
    final to = _toId;
    if (from == null || to == null) {
      showMsg(context, app.tr('Choose both From and To.', 'எங்கிருந்து, எங்கு இரண்டையும் தேர்வு செய்யுங்கள்.'));
      return;
    }
    if (from == to) {
      showMsg(context, app.tr('From and To must be different.', 'தொடக்கமும் சேருமிடமும் வேறுபட வேண்டும்.'));
      return;
    }
    _go(SavedSearch(from, to, _viaId));
  }

  void _go(SavedSearch s) {
    setState(() {
      _fromId = s.fromId;
      _toId = s.toId;
      _viaId = s.viaId;
    });
    app.setString('bus.lastFrom', s.fromId.toString());
    app.setString('bus.lastTo', s.toId.toString());
    repo.addRecent(s);
    repo.logEvent('bus_search', entityType: 'search', detail: '${s.fromId}>${s.toId}');
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BusResultsScreen(fromId: s.fromId, toId: s.toId, viaId: s.viaId, date: _date),
      ),
    );
  }

  Future<void> _serverDialog() async {
    final r = await showFieldsDialog(
      context,
      title: app.tr('Server address', 'சர்வர் முகவரி'),
      note: app.tr('Example: https://api.yoursite.com', 'எ.கா: https://api.yoursite.com'),
      fields: [FieldSpec(app.tr('Address', 'முகவரி'), initial: app.serverText, keyboard: TextInputType.url)],
      okLabel: app.tr('Save', 'சேமி'),
    );
    if (r == null) return;
    await app.setServer(r[0]);
    repo.sync();
  }

  /// One place row of the planner: round soft icon, small label, big name.
  Widget _place({
    required String label,
    required int? id,
    required String hint,
    required IconData icon,
    required VoidCallback onTap,
    VoidCallback? onIconTap,
  }) {
    final name = id == null ? '' : repo.placeName(id);
    return Row(
      children: [
        GestureDetector(
          onTap: onIconTap ?? onTap,
          child: Container(
            width: 54,
            height: 54,
            decoration: const BoxDecoration(color: kNxSoft, shape: BoxShape.circle),
            child: Icon(icon, color: icon == Icons.location_on_outlined ? kNxGold : kNxNavy, size: 27),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: ts(bs(15), color: kNxMuted, height: 1.2)),
                  const SizedBox(height: 2),
                  Padding(
                    padding: const EdgeInsets.only(right: 54),
                    child: Text(
                      name.isEmpty ? hint : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ts(bs(23), weight: FontWeight.w800, color: name.isEmpty ? kMuted : kNxInk, height: 1.2),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _day(String label, bool on, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            boxShadow: on ? const [BoxShadow(color: Color(0x1A1D5282), blurRadius: 6, offset: Offset(0, 2))] : const [],
          ),
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(bs(17), weight: FontWeight.w800, color: kNxNavy)),
        ),
      ),
    );
  }

  Widget _searchCard() {
    final today = dayOnly(DateTime.now());
    final tomorrow = today.add(const Duration(days: 1));
    final isToday = sameDay(_date, today);
    final isTomorrow = sameDay(_date, tomorrow);
    final custom = !isToday && !isTomorrow;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NxSectionHead(app.tr('Plan your trip', 'பயணத்தைத் திட்டமிடுங்கள்'), size: app.lang == 'ta' ? 21 : 22),
        Container(
          padding: const EdgeInsets.fromLTRB(18, 10, 14, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: kNxBorder, width: 1.5),
            boxShadow: const [BoxShadow(color: Color(0x0F1D5282), blurRadius: 12, offset: Offset(0, 4))],
          ),
          child: Stack(
            children: [
              Column(
                children: [
                  _place(
                    label: app.tr('From', 'இருந்து'),
                    id: _fromId,
                    hint: app.tr('Choose starting place', 'தொடங்கும் இடம்'),
                    icon: Icons.my_location_rounded,
                    onTap: _pickFrom,
                    onIconTap: () => setState(() => _fromId = repo.placeByName('Aruppukottai')?.id ?? _fromId),
                  ),
                  const NxFadeLine(margin: EdgeInsets.only(left: 70, right: 62)),
                  _place(
                    label: app.tr('To', 'செல்லும் இடம்'),
                    id: _toId,
                    hint: app.tr('Choose destination', 'சேருமிடம்'),
                    icon: Icons.location_on_outlined,
                    onTap: _pickTo,
                  ),
                ],
              ),
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                child: Center(
                  child: GestureDetector(
                    onTap: _swap,
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(color: kNxSoft, borderRadius: BorderRadius.circular(16), border: Border.all(color: kNxBorder)),
                      child: const Icon(Icons.swap_vert_rounded, color: kNxNavy, size: 25),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (_viaId == null)
          InkWell(
            onTap: _pickVia,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.add_circle_outline_rounded, size: 24, color: kNxNavy),
                  const SizedBox(width: 10),
                  Flexible(child: Text(app.tr('Add a via stop', 'வழி நிறுத்தம் சேர்க்கவும்'), style: ts(bs(18), weight: FontWeight.w600, color: kNxNavy))),
                ],
              ),
            ),
          )
        else
          Container(
            padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
            decoration: BoxDecoration(color: kNxSoft, borderRadius: BorderRadius.circular(16), border: Border.all(color: kNxBorder)),
            child: Row(
              children: [
                const Icon(Icons.alt_route, color: kNxNavy, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: _pickVia,
                    child: Text('${app.tr('Via', 'வழி')}: ${repo.placeName(_viaId!)}', style: ts(bs(17), weight: FontWeight.w800, color: kNxInk), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
                IconButton(icon: const Icon(Icons.close_rounded, size: 21, color: kNxInk), onPressed: () => setState(() => _viaId = null)),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(color: const Color(0xFFE8EEF7), borderRadius: BorderRadius.circular(22), border: Border.all(color: kNxBorder)),
          child: Row(
            children: [
              _day(app.tr('Today', 'இன்று'), isToday, () => setState(() => _date = today)),
              _day(app.tr('Tomorrow', 'நாளை'), isTomorrow, () => setState(() => _date = tomorrow)),
              _day(custom ? fmtDate(_date) : app.tr('Pick date', 'தேதி'), custom, _pickDate),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _searchButton(),
      ],
    );
  }

  Widget _searchButton() {
    return Material(
      color: Colors.transparent,
      child: Ink(
        height: 62,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(colors: [Color(0xFF2B7BAE), Color(0xFF1B4F80)]),
          boxShadow: const [BoxShadow(color: Color(0x401D5282), blurRadius: 12, offset: Offset(0, 5))],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: _search,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.search_rounded, color: Color(0xFFFFD275), size: 30),
              const SizedBox(width: 12),
              Text(app.tr('Search buses', 'பேருந்துகளைத் தேடு'), style: ts(bs(21), weight: FontWeight.w800, color: Colors.white)),
            ],
          ),
        ),
      ),
    );
  }

  /// Well-known places people travel to from Aruppukottai. Only those that exist in the timetable are shown.
  List<Place> _popular() {
    const names = ['Madurai', 'Virudhunagar', 'Sivakasi', 'Rajapalayam', 'Tirunelveli', 'Coimbatore', 'Chennai', 'Thoothukudi', 'Rameswaram', 'Kovilpatti'];
    final out = <Place>[];
    for (final n in names) {
      final p = repo.placeByName(n);
      if (p != null && p.id != _fromId) out.add(p);
      if (out.length >= 8) break;
    }
    return out;
  }

  Widget _statusCard() {
    if (!app.serverConfigured) {
      return SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.link_off, color: kRed),
              const SizedBox(width: 10),
              Expanded(
                child: Text(app.tr('The server address is not set.', 'சர்வர் முகவரி அமைக்கப்படவில்லை.'), style: ts(15, weight: FontWeight.w700)),
              ),
            ]),
            const SizedBox(height: 10),
            FilledButton(onPressed: _serverDialog, child: Text(app.tr('Set server address', 'சர்வர் முகவரியை அமை'))),
          ],
        ),
      );
    }
    if (repo.syncing && !repo.hasData) {
      return SoftCard(
        child: Row(children: [
          const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
          const SizedBox(width: 14),
          Expanded(
            child: Text(app.tr('Getting the latest bus timetable...', 'சமீபத்திய பேருந்து நேரங்களைப் பெறுகிறது...'), style: ts(14.5, weight: FontWeight.w600)),
          ),
        ]),
      );
    }
    if (!repo.hasData) {
      return SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.cloud_off, color: kMuted),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  repo.lastError ?? app.tr('No bus timetable yet.', 'பேருந்து நேரங்கள் இன்னும் இல்லை.'),
                  style: ts(14, color: kMuted, height: 1.35),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: () => repo.sync(),
              icon: const Icon(Icons.refresh_rounded),
              label: Text(app.tr('Try again', 'மீண்டும் முயற்சி')),
            ),
          ],
        ),
      );
    }
    final ok = repo.lastError == null;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 6, 8),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: kNxBorder, width: 1.5)),
      child: Row(
        children: [
          Icon(ok ? Icons.info_outline_rounded : Icons.warning_amber_rounded, size: 24, color: ok ? kNxNavy : const Color(0xFFB26A00)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              ok
                  ? app.tr('Timetable updated ${agoText(repo.lastSync)}', 'நேரங்கள் புதுப்பிக்கப்பட்டது: ${agoText(repo.lastSync)}')
                  : '${repo.lastError} ${app.tr('Showing the last saved timetable.', 'கடைசியாகச் சேமித்த நேரங்கள் காட்டப்படுகின்றன.')}',
              style: ts(bs(15), color: kNxMuted, weight: FontWeight.w600, height: 1.3),
            ),
          ),
          repo.syncing
              ? const Padding(padding: EdgeInsets.all(14), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))
              : IconButton(
                  tooltip: app.tr('Refresh', 'புதுப்பி'),
                  icon: const Icon(Icons.refresh_rounded, size: 26, color: kNxInk),
                  onPressed: () => repo.sync(),
                ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: busListen,
      builder: (context, _) {
        _ensureDefaults();
        final notices = repo.activeNotices(DateTime.now());
        final recents = repo.recents.where((s) => repo.places[s.fromId] != null && repo.places[s.toId] != null).toList();
        final popular = _popular();
        return FontTestWrap(builder: (context) => Scaffold(
          backgroundColor: kNxBg,
          body: Column(
            children: [
              const NxTopBar(),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    NxHero(
                      eyebrow: app.tr('Local travel', 'உள்ளூர் பயணம்'),
                      title: app.tr('Bus Timings', 'பேருந்து நேரங்கள்'),
                      subtitle: app.tr('Buses coming to our town', 'நம் ஊருக்கு வரும் பேருந்துகள்'),
                      place: app.tr('Aruppukottai', 'அருப்புக்கோட்டை'),
                      asset: 'bus',
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _searchCard(),
                          const SizedBox(height: 16),
                          _statusCard(),
                          if (recents.isNotEmpty) ...[
                            NxSectionHead(app.tr('Recent searches', 'சமீப தேடல்கள்')),
                            for (var i = 0; i < recents.length; i++)
                              NxLinkRow(
                                icon: Icons.history_rounded,
                                label: '${repo.placeName(recents[i].fromId)} → ${repo.placeName(recents[i].toId)}',
                                last: i == recents.length - 1,
                                onTap: () => _go(recents[i]),
                              ),
                          ],
                          if (popular.isNotEmpty) ...[
                            NxSectionHead(app.tr('Popular places', 'பிரபல இடங்கள்')),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                for (final p in popular)
                                  InkWell(
                                    borderRadius: BorderRadius.circular(26),
                                    onTap: () {
                                      setState(() => _toId = p.id);
                                      _search();
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26), border: Border.all(color: kNxBorder, width: 1.5)),
                                      child: Text(p.name(app.lang), style: ts(bs(18), weight: FontWeight.w700, color: kNxNavy)),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                          NxSectionHead(app.tr('Quick links', 'விரைவு இணைப்புகள்')),
                          NxLinkRow(
                            icon: Icons.departure_board_rounded,
                            label: app.tr('Bus stand board', 'பேருந்து நிலையம்'),
                            onTap: () {
                              final id = _fromId ?? repo.placeByName('Aruppukottai')?.id;
                              if (id == null) {
                                showMsg(context, app.tr('Timetable is not downloaded yet.', 'நேரங்கள் இன்னும் பதிவிறக்கப்படவில்லை.'));
                                return;
                              }
                              Navigator.push(context, MaterialPageRoute(builder: (_) => DeparturesScreen(placeId: id)));
                            },
                          ),
                          NxLinkRow(
                            icon: Icons.campaign_rounded,
                            label: app.tr('Notices', 'அறிவிப்புகள்'),
                            badge: notices.isEmpty ? null : '${notices.length}',
                            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NoticesScreen())),
                          ),
                          NxLinkRow(
                            icon: Icons.more_time_rounded,
                            label: app.tr('Add bus / timing', 'நேரம் சேர்க்க'),
                            onTap: () => openAddBus(context),
                          ),
                          NxLinkRow(
                            icon: Icons.fact_check_outlined,
                            label: app.tr('My entries', 'என் பதிவுகள்'),
                            last: true,
                            onTap: () => openMyEntries(context),
                          ),
                          if ((repo.settings['Bus.DisclaimerEn'] ?? '').isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 18),
                              child: Text(
                                app.tr(repo.settings['Bus.DisclaimerEn'] ?? '', repo.settings['Bus.DisclaimerTa'] ?? ''),
                                style: ts(12.5, color: kNxMuted, height: 1.4),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ));
      },
    );
  }
}
