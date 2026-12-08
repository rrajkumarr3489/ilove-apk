import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../bus/bus_api.dart';
import '../screen_header.dart';
import '../theme.dart';
import '../widgets.dart' show LangToggle;
import 'train_repo.dart';
import 'train_submit.dart';

/// Train Timings (ரயில் நேரங்கள்): same look and flow as Bus Timings.
/// Home: From / To, Today / Tomorrow / date, Search, recent + popular, quick links. Then: results, station board, find a train, train detail.
/// Everybody can look. Signed-in users can add their own trains (no approval) from "Add train / timing".

const Color _kBg = Color(0xFFF5F8FE); // same soft page colour as the Bus screens

Widget _langToggle() => Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: Colors.white.withAlpha(235), borderRadius: BorderRadius.circular(24)),
      child: const LangToggle(),
    );

/// The same animated header as Bus Timings (here with a moving train).
Widget _header(String title, String subtitle, {bool showLang = true}) => ScreenHeader(
      kind: HeaderKind.train,
      title: title,
      subtitle: subtitle,
      trailing: showLang ? [_langToggle()] : const [],
    );

void _msg(BuildContext context, String text) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 2)));
}

// ===================================================================== shared small widgets

class TrainBubble extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const TrainBubble(this.icon, {super.key, required this.color, this.size = 54});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color.withAlpha(30), shape: BoxShape.circle),
        child: Icon(icon, color: color, size: size * 0.5),
      );
}

class TrainSection extends StatelessWidget {
  final String text;
  const TrainSection(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
        child: Text(text, style: tts(16.5, weight: FontWeight.w800)),
      );
}

/// Today / Tomorrow / Date as one soft capsule with the chosen one in blue.
class TrainDateSeg extends StatelessWidget {
  final DateTime date;
  final ValueChanged<DateTime> onChanged;
  final int maxDays;
  const TrainDateSeg({super.key, required this.date, required this.onChanged, this.maxDays = 60});

  @override
  Widget build(BuildContext context) {
    final today = tDayOnly(DateTime.now());
    final tomorrow = today.add(const Duration(days: 1));
    final isToday = tSameDay(date, today);
    final isTomorrow = tSameDay(date, tomorrow);
    final other = !isToday && !isTomorrow;
    Widget seg(String label, bool on, VoidCallback onTap, {IconData? icon}) {
      return Expanded(
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: on ? kBrand : Colors.transparent, borderRadius: BorderRadius.circular(16)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon ?? (on ? Icons.check_rounded : Icons.circle_outlined), size: 18, color: on ? Colors.white : kBrand),
              const SizedBox(width: 6),
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: tts(15, weight: FontWeight.w800, color: on ? Colors.white : kInk))),
            ]),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(color: kTintSoft, borderRadius: BorderRadius.circular(20), border: Border.all(color: kLine)),
      child: Row(children: [
        seg(app.tr('Today', 'இன்று'), isToday, () => onChanged(today)),
        seg(app.tr('Tomorrow', 'நாளை'), isTomorrow, () => onChanged(tomorrow)),
        seg(other ? tFmtDate(date) : app.tr('Date', 'தேதி'), other, () async {
          final d = await showDatePicker(context: context, initialDate: date, firstDate: today, lastDate: today.add(Duration(days: maxDays)));
          if (d != null) onChanged(tDayOnly(d));
        }, icon: Icons.calendar_month_rounded),
      ]),
    );
  }
}

class TrainDaysDots extends StatelessWidget {
  final String runDays;
  const TrainDaysDots(this.runDays, {super.key});

  @override
  Widget build(BuildContext context) {
    final pc = kBrand;
    final dots = <Widget>[];
    for (var i = 0; i < 7; i++) {
      final on = runDays.length == 7 && runDays[i] == '1';
      dots.add(Container(
        width: 20,
        height: 20,
        margin: const EdgeInsets.only(right: 3),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: on ? pc.withAlpha(34) : Colors.transparent, borderRadius: BorderRadius.circular(6)),
        child: Text(tDayShort[i], style: tts(10, weight: FontWeight.w800, color: on ? pc : const Color(0xFFB5BCC6))),
      ));
    }
    return Row(mainAxisSize: MainAxisSize.min, children: dots);
  }
}

/// One train in a list: number chip, name, type, [middle] (times / route), running days.
class TrainCard extends StatelessWidget {
  final Map<String, dynamic> t;
  final Widget middle;
  final VoidCallback? onTap;
  const TrainCard({super.key, required this.t, required this.middle, this.onTap});

  @override
  Widget build(BuildContext context) {
    final type = tS(t['trainType']);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: kLine)),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap ?? () => openTrain(context, tInt(t['trainId'])),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(color: kBrand, borderRadius: BorderRadius.circular(9)),
                  child: Text(tS(t['trainNo']), style: tts(12.5, weight: FontWeight.w800, color: Colors.white)),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(tT(t, 'nameEn', 'nameTa'), maxLines: 1, overflow: TextOverflow.ellipsis, style: tts(15, weight: FontWeight.w800))),
                if (type.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(left: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: kTint, borderRadius: BorderRadius.circular(8)),
                    child: Text(type, style: tts(10.5, weight: FontWeight.w800, color: kChipText)),
                  ),
              ]),
              const SizedBox(height: 12),
              middle,
              const SizedBox(height: 10),
              Row(children: [
                TrainDaysDots(tS(t['runDays'])),
                const Spacer(),
                const Icon(Icons.chevron_right_rounded, color: kMuted),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

class TrainEmpty extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? action;
  const TrainEmpty({super.key, required this.icon, required this.text, this.action});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
        child: Column(children: [
          TrainBubble(icon, color: kMuted, size: 64),
          const SizedBox(height: 14),
          Text(text, textAlign: TextAlign.center, style: tts(14, color: kMuted, height: 1.45)),
          if (action != null) ...[const SizedBox(height: 14), action!],
        ]),
      );
}

/// Big blue button (same look as the bus "Search buses" button).
class TrainButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool busy;
  const TrainButton({super.key, required this.label, this.icon, this.onTap, this.busy = false});

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !busy;
    return Opacity(
      opacity: onTap == null && !busy ? 0.55 : 1,
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          gradient: kButtonGradient,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: kBrand.withAlpha(90), blurRadius: 14, offset: const Offset(0, 6))],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: enabled ? onTap : null,
            child: Center(
              child: busy
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.6, color: Colors.white))
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      if (icon != null) ...[Icon(icon, color: Colors.white, size: 22), const SizedBox(width: 10)],
                      Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: tts(16, weight: FontWeight.w800, color: Colors.white))),
                    ]),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _liveBtn(String url) {
  return Builder(
    builder: (context) => GestureDetector(
      onTap: () async {
        final u = Uri.tryParse(url);
        if (u != null) await launchUrl(u, mode: LaunchMode.externalApplication);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: kBrand.withAlpha(24), borderRadius: BorderRadius.circular(16), border: Border.all(color: kBrand.withAlpha(120))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.sensors_rounded, size: 19, color: kBrand),
          const SizedBox(width: 8),
          Text(app.tr('Live running status (NTES)', 'நேரலை ரயில் நிலை (NTES)'), style: tts(13.5, weight: FontWeight.w800, color: kBrand)),
        ]),
      ),
    ),
  );
}

Widget _noticeBox() {
  final n = trainRepo.notice;
  if (n.isEmpty) return const SizedBox.shrink();
  return Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.info_outline_rounded, size: 17, color: kMuted),
      const SizedBox(width: 8),
      Expanded(child: Text(n, style: tts(12, color: kMuted, height: 1.4))),
    ]),
  );
}

// ===================================================================== navigation helpers

void openTrain(BuildContext context, int? id) {
  if (id == null) return;
  Navigator.push(context, MaterialPageRoute(builder: (_) => TrainDetailScreen(trainId: id)));
}

/// Full-screen station picker. Returns the chosen stationId.
Future<int?> pickTrainStation(BuildContext context, String title, {bool allowAdd = false}) {
  return Navigator.push<int>(context, MaterialPageRoute(builder: (_) => StationPickerScreen(title: title, allowAdd: allowAdd)));
}

// ===================================================================== HOME

class TrainScreen extends StatefulWidget {
  const TrainScreen({super.key});

  @override
  State<TrainScreen> createState() => _TrainScreenState();
}

class _TrainScreenState extends State<TrainScreen> {
  int? _fromId;
  int? _toId;
  DateTime _date = tDayOnly(DateTime.now());

  @override
  void initState() {
    super.initState();
    _fromId = int.tryParse(app.getString('train.lastFrom') ?? '');
    _toId = int.tryParse(app.getString('train.lastTo') ?? '');
    trainRepo.load(force: true);
  }

  void _defaults() {
    if (_fromId == null || trainRepo.station(_fromId) == null) _fromId = trainRepo.homeId;
    if (_toId != null && trainRepo.station(_toId) == null) _toId = null;
  }

  Future<void> _pickFrom() async {
    final id = await pickTrainStation(context, app.tr('From', 'எங்கிருந்து'));
    if (id != null) setState(() => _fromId = id);
  }

  Future<void> _pickTo() async {
    final id = await pickTrainStation(context, app.tr('To', 'எங்கு'));
    if (id != null) setState(() => _toId = id);
  }

  void _swap() => setState(() {
        final t = _fromId;
        _fromId = _toId;
        _toId = t;
      });

  void _search() {
    final from = _fromId;
    final to = _toId;
    if (from == null || to == null) {
      _msg(context, app.tr('Choose both From and To.', 'எங்கிருந்து, எங்கு இரண்டையும் தேர்வு செய்யுங்கள்.'));
      return;
    }
    if (from == to) {
      _msg(context, app.tr('From and To must be different.', 'தொடக்கமும் சேருமிடமும் வேறுபட வேண்டும்.'));
      return;
    }
    _go(from, to);
  }

  void _go(int from, int to) {
    setState(() {
      _fromId = from;
      _toId = to;
    });
    trainRepo.addRecent(from, to);
    Navigator.push(context, MaterialPageRoute(builder: (_) => TrainResultsScreen(fromId: from, toId: to, date: _date)));
  }

  Widget _field({required String label, required int? id, required String hint, required VoidCallback onTap, required IconData icon, required Color color, required bool soft}) {
    final name = id == null ? '' : trainRepo.name(id);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 64, 12),
        decoration: BoxDecoration(
          color: soft ? kTintSoft : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: soft ? kLine : kBrand, width: soft ? 1 : 1.6),
        ),
        child: Row(children: [
          TrainBubble(icon, color: color, size: 52),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: tts(12, color: kMuted)),
              const SizedBox(height: 2),
              Text(name.isEmpty ? hint : name, maxLines: 1, overflow: TextOverflow.ellipsis, style: tts(17, weight: FontWeight.w800, color: name.isEmpty ? kMuted : kInk)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _searchCard() {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Stack(alignment: Alignment.centerRight, children: [
        Column(children: [
          _field(
              label: app.tr('From', 'எங்கிருந்து'),
              id: _fromId,
              hint: app.tr('Choose starting station', 'தொடங்கும் நிலையம்'),
              onTap: _pickFrom,
              icon: Icons.trip_origin,
              color: kGreen,
              soft: true),
          Padding(
            padding: const EdgeInsets.only(left: 38),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                height: 22,
                child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: List.generate(3, (_) => Container(width: 3, height: 3, decoration: const BoxDecoration(color: kMuted, shape: BoxShape.circle)))),
              ),
            ),
          ),
          _field(
              label: app.tr('To', 'எங்கு'),
              id: _toId,
              hint: app.tr('Choose destination', 'சேருமிடம்'),
              onTap: _pickTo,
              icon: Icons.location_on,
              color: kRed,
              soft: false),
        ]),
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Material(
            color: Colors.white,
            elevation: 4,
            shadowColor: kBrand.withAlpha(90),
            shape: const CircleBorder(),
            child: IconButton(tooltip: app.tr('Swap', 'மாற்று'), icon: const Icon(Icons.swap_vert_rounded, color: kBrand), onPressed: _swap),
          ),
        ),
      ]),
      const SizedBox(height: 16),
      TrainDateSeg(date: _date, onChanged: (d) => setState(() => _date = d)),
      const SizedBox(height: 16),
      TrainButton(label: app.tr('Search trains', 'ரயில்களைத் தேடு'), icon: Icons.search_rounded, onTap: _search),
    ]);
  }

  Widget _statusCard() {
    if (trainRepo.loading && !trainRepo.hasData) {
      return _statusBox(kBrand, const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4)), app.tr('Getting the latest train timetable...', 'சமீபத்திய ரயில் நேரங்களைப் பெறுகிறது...'), false);
    }
    if (!trainRepo.hasData) {
      return _statusBox(kAmber, const Icon(Icons.cloud_off_rounded, size: 18, color: Color(0xFFB26A00)), trainRepo.error ?? app.tr('No train timetable yet.', 'ரயில் நேரங்கள் இன்னும் இல்லை.'), true);
    }
    final upd = trainRepo.updatedOn;
    final text = upd.isNotEmpty
        ? app.tr('Timetable updated: $upd', 'நேரங்கள் புதுப்பிக்கப்பட்டது: $upd')
        : app.tr('${trainRepo.trainTotal} trains stop at ${trainRepo.homeName}', '${trainRepo.homeName} வழியாக ${trainRepo.trainTotal} ரயில்கள்');
    return _statusBox(kGreen, const Icon(Icons.check_circle_rounded, size: 18, color: kGreen), text, true);
  }

  Widget _statusBox(Color c, Widget lead, String text, bool refresh) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
      decoration: BoxDecoration(color: c.withAlpha(22), borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        lead,
        const SizedBox(width: 10),
        Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(text, style: tts(13, color: kMuted, weight: FontWeight.w600, height: 1.3)))),
        if (refresh)
          trainRepo.loading
              ? const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
              : IconButton(visualDensity: VisualDensity.compact, tooltip: app.tr('Refresh', 'புதுப்பி'), icon: const Icon(Icons.refresh_rounded, size: 21), onPressed: () => trainRepo.load(force: true)),
      ]),
    );
  }

  /// Stations that trains reach from here, biggest first (only stations that have trains).
  List<Map<String, dynamic>> _popular() {
    final list = trainRepo.stations.where((s) => tInt(s['stationId']) != _fromId && (tInt(s['trainCount']) ?? 0) > 0).toList();
    list.sort((a, b) => (tInt(b['trainCount']) ?? 0).compareTo(tInt(a['trainCount']) ?? 0));
    return list.take(8).toList();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([app, trainRepo]),
      builder: (context, _) {
        _defaults();
        final recents = trainRepo.recents();
        final popular = _popular();
        return Scaffold(
          backgroundColor: _kBg,
          body: RefreshIndicator(
            onRefresh: () => trainRepo.load(force: true),
            child: ListView(
              padding: EdgeInsets.zero,
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                _header(app.tr('Train Timings', 'ரயில் நேரங்கள்'), app.tr('Find the next train from and to Aruppukottai', 'அருப்புக்கோட்டைக்கு வரும், செல்லும் ரயில்களைத் தேடுங்கள்')),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                  child: Text(app.tr('Plan your journey', 'பயணத்தைத் திட்டமிடுங்கள்'), style: tts(19, weight: FontWeight.w800)),
                ),
                Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 0), child: _searchCard()),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _statusCard(),
                    if (recents.isNotEmpty) ...[
                      TrainSection(app.tr('Recent searches', 'சமீபத்திய தேடல்கள்')),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final r in recents)
                          ActionChip(
                            backgroundColor: Colors.white,
                            side: BorderSide(color: kBrand.withAlpha(70)),
                            avatar: const Icon(Icons.history_rounded, size: 17, color: kBrand),
                            label: Text('${trainRepo.name(r[0])} → ${trainRepo.name(r[1])}', style: tts(14, weight: FontWeight.w700)),
                            onPressed: () => _go(r[0], r[1]),
                          ),
                      ]),
                    ],
                    if (popular.isNotEmpty) ...[
                      TrainSection(app.tr('Popular from ${trainRepo.name(_fromId)}', '${trainRepo.name(_fromId)} இலிருந்து பிரபலமானவை')),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final s in popular)
                          ActionChip(
                            backgroundColor: kTint,
                            side: BorderSide(color: kBrand.withAlpha(60)),
                            avatar: const Icon(Icons.near_me_rounded, size: 16, color: kBrand),
                            label: Text(tT(s, 'nameEn', 'nameTa'), style: tts(14, weight: FontWeight.w700, color: kChipText)),
                            onPressed: () {
                              final to = tInt(s['stationId']);
                              if (to != null && _fromId != null) _go(_fromId!, to);
                            },
                          ),
                      ]),
                    ],
                    TrainSection(app.tr('Quick links', 'விரைவு இணைப்புகள்')),
                    Row(children: [
                      Expanded(
                        child: _QuickTile(
                          color: kBrand,
                          icon: Icons.departure_board_rounded,
                          label: app.tr('Station board', 'நிலைய அட்டவணை'),
                          onTap: () {
                            final id = _fromId ?? trainRepo.homeId;
                            if (id == null) {
                              _msg(context, app.tr('Timetable is not downloaded yet.', 'நேரங்கள் இன்னும் பதிவிறக்கப்படவில்லை.'));
                              return;
                            }
                            Navigator.push(context, MaterialPageRoute(builder: (_) => TrainBoardScreen(stationId: id, date: _date)));
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _QuickTile(
                          color: kBrandLight,
                          icon: Icons.confirmation_number_rounded,
                          label: app.tr('Find a train', 'ரயில் தேடு'),
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TrainFindScreen())),
                        ),
                      ),
                    ]),
                    if (trainRepo.allowSubmit) ...[
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(
                          child: _QuickTile(
                            color: const Color(0xFF2E7D32),
                            icon: Icons.add_road_rounded,
                            label: app.tr('Add train / timing', 'ரயில் / நேரம் சேர்'),
                            onTap: () async {
                              final saved = await openAddTrain(context);
                              if (saved) trainRepo.load(force: true);
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _QuickTile(
                            color: const Color(0xFF6A1B9A),
                            icon: Icons.history_edu_rounded,
                            label: app.tr('My entries', 'என் பதிவுகள்'),
                            onTap: () => openMyTrains(context),
                          ),
                        ),
                      ]),
                    ],
                    _noticeBox(),
                    if (trainRepo.liveUrl.isNotEmpty) ...[const SizedBox(height: 14), _liveBtn(trainRepo.liveUrl)],
                  ]),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _QuickTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;
  const _QuickTile({required this.icon, required this.color, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: Column(children: [
        TrainBubble(icon, color: color, size: 54),
        const SizedBox(height: 10),
        Text(label, textAlign: TextAlign.center, style: tts(13, weight: FontWeight.w700, height: 1.25)),
      ]),
    );
  }
}

// ===================================================================== STATION PICKER

class StationPickerScreen extends StatefulWidget {
  final String title;
  final bool allowAdd;
  const StationPickerScreen({super.key, required this.title, this.allowAdd = false});

  @override
  State<StationPickerScreen> createState() => _StationPickerScreenState();
}

class _StationPickerScreenState extends State<StationPickerScreen> {
  String _q = '';
  bool _adding = false;

  Future<void> _addNew() async {
    final en = TextEditingController(text: _q.trim());
    final ta = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(app.tr('Add a station', 'நிலையம் சேர்')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: en, decoration: InputDecoration(labelText: app.tr('Station name (English) *', 'நிலையப் பெயர் (ஆங்கிலம்) *'))),
          const SizedBox(height: 8),
          TextField(controller: ta, decoration: InputDecoration(labelText: app.tr('Name in Tamil (optional)', 'தமிழ் பெயர் (விருப்பம்)'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(app.tr('Cancel', 'ரத்து'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(app.tr('Add', 'சேர்'))),
        ],
      ),
    );
    final nameEn = en.text.trim();
    final nameTa = ta.text.trim();
    en.dispose();
    ta.dispose();
    if (ok != true || !mounted) return;
    if (nameEn.length < 2) {
      _msg(context, app.tr('Enter the station name.', 'நிலையப் பெயரை உள்ளிடுங்கள்.'));
      return;
    }
    setState(() => _adding = true);
    try {
      final r = await BusApi.post('/train/stations', {'nameEn': nameEn, 'nameTa': nameTa}) as Map<String, dynamic>;
      trainRepo.addStationLocal(r);
      if (mounted) Navigator.pop(context, tInt(r['stationId']));
    } catch (e) {
      if (mounted) {
        setState(() => _adding = false);
        _msg(context, BusApi.friendly(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([app, trainRepo]),
      builder: (context, _) {
        final q = _q.trim().toLowerCase();
        final list = trainRepo.stations.where((s) => q.isEmpty || '${tS(s['nameEn'])} ${tS(s['nameTa'])} ${tS(s['code'])}'.toLowerCase().contains(q)).toList();
        return Scaffold(
          backgroundColor: _kBg,
          body: SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Row(children: [
                  HeaderButton(icon: Icons.arrow_back_rounded, onTap: () => Navigator.maybePop(context)),
                  const SizedBox(width: 12),
                  Expanded(child: Text(widget.title, style: tts(20, weight: FontWeight.w800))),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: TextField(
                  autofocus: false,
                  onChanged: (v) => setState(() => _q = v),
                  style: tts(15, weight: FontWeight.w600),
                  decoration: InputDecoration(
                    hintText: app.tr('Search station or code', 'நிலையம் அல்லது குறியீடு தேடு'),
                    prefixIcon: const Icon(Icons.search_rounded, color: kBrand),
                    filled: true,
                    fillColor: kTintSoft,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                  ),
                ),
              ),
              if (_adding) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: list.isEmpty
                    ? ListView(children: [
                        TrainEmpty(
                          icon: Icons.location_off_rounded,
                          text: app.tr('No station found', 'நிலையம் இல்லை'),
                          action: widget.allowAdd ? FilledButton.icon(onPressed: _adding ? null : _addNew, icon: const Icon(Icons.add_rounded), label: Text(app.tr('Add this station', 'இந்த நிலையத்தைச் சேர்'))) : null,
                        ),
                      ])
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        itemCount: list.length + (widget.allowAdd ? 1 : 0),
                        itemBuilder: (_, i) {
                          if (i == list.length) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: TextButton.icon(onPressed: _adding ? null : _addNew, icon: const Icon(Icons.add_circle_outline_rounded), label: Text(app.tr('Station not listed? Add it', 'நிலையம் இல்லையா? சேர்க்கவும்'))),
                            );
                          }
                          final s = list[i];
                          final n = tInt(s['trainCount']) ?? 0;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kLine)),
                            child: ListTile(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              leading: Container(
                                width: 52,
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(color: kTint, borderRadius: BorderRadius.circular(10)),
                                child: Text(tS(s['code']), style: tts(12, weight: FontWeight.w800, color: kChipText)),
                              ),
                              title: Text(tT(s, 'nameEn', 'nameTa'), style: tts(15, weight: FontWeight.w800)),
                              subtitle: Text(app.tr('$n trains', '$n ரயில்கள்'), style: tts(12, color: kMuted)),
                              onTap: () => Navigator.pop(context, tInt(s['stationId'])),
                            ),
                          );
                        },
                      ),
              ),
            ]),
          ),
        );
      },
    );
  }
}

// ===================================================================== RESULTS (between two stations)

class TrainResultsScreen extends StatefulWidget {
  final int fromId;
  final int toId;
  final DateTime date;
  const TrainResultsScreen({super.key, required this.fromId, required this.toId, required this.date});

  @override
  State<TrainResultsScreen> createState() => _TrainResultsScreenState();
}

class _TrainResultsScreenState extends State<TrainResultsScreen> {
  List<Map<String, dynamic>> _all = [];
  bool _loading = true;
  String? _err;
  late DateTime _date = widget.date;
  bool _allDays = false;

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
      final r = await BusApi.get('/train/search?fromId=${widget.fromId}&toId=${widget.toId}');
      if (!mounted) return;
      setState(() {
        _all = tRows(r);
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

  Widget _card(Map<String, dynamic> t) {
    final dep = tS(t['fromDep']);
    final arr = tS(t['toArr']);
    final plus = (tInt(t['toDay']) ?? 1) - (tInt(t['fromDay']) ?? 1);
    final km = tInt(t['distanceKm']);
    final dur = tDur(tInt(t['durationMin']));
    return TrainCard(
      t: t,
      middle: Row(children: [
        Text(dep.isEmpty ? '--:--' : dep, style: tts(24, weight: FontWeight.w900)),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(children: [
              Text(dur, style: tts(11.5, weight: FontWeight.w700, color: kMuted)),
              Row(children: [
                Expanded(child: Container(height: 1.6, color: kLine)),
                const Icon(Icons.train_rounded, size: 17, color: kBrand),
                Expanded(child: Container(height: 1.6, color: kLine)),
              ]),
              Text(km != null && km > 0 ? '$km km' : ' ', style: tts(10.5, color: kMuted)),
            ]),
          ),
        ),
        Text(arr.isEmpty ? '--:--' : arr, style: tts(24, weight: FontWeight.w900)),
        if (plus > 0) Padding(padding: const EdgeInsets.only(left: 3, bottom: 10), child: Text('+$plus', style: tts(11, weight: FontWeight.w800, color: kRed))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([app, trainRepo]),
      builder: (context, _) {
        final shown = _allDays ? _all : _all.where((t) => tRunsOn(tS(t['runDays']), _date, tInt(t['fromDay']) ?? 1)).toList();
        final title = '${trainRepo.name(widget.fromId)} → ${trainRepo.name(widget.toId)}';
        return Scaffold(
          backgroundColor: _kBg,
          body: RefreshIndicator(
            onRefresh: _load,
            child: ListView(padding: EdgeInsets.zero, physics: const AlwaysScrollableScrollPhysics(), children: [
              _header(title, _allDays ? app.tr('All days', 'எல்லா நாட்கள்') : '${tDayLong[_date.weekday - 1]}, ${tFmtDate(_date)}'),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  TrainDateSeg(date: _date, onChanged: (d) => setState(() {
                        _date = d;
                        _allDays = false;
                      })),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilterChip(
                      selected: _allDays,
                      onSelected: (v) => setState(() => _allDays = v),
                      label: Text(app.tr('Show all days', 'எல்லா நாட்களும் காட்டு'), style: tts(12.5, weight: FontWeight.w700)),
                      selectedColor: kTint,
                      checkmarkColor: kBrand,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_loading) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
                  if (!_loading && _err != null)
                    TrainEmpty(icon: Icons.cloud_off_rounded, text: _err!, action: TextButton(onPressed: _load, child: Text(app.tr('Try again', 'மீண்டும் முயற்சி')))),
                  if (!_loading && _err == null && _all.isEmpty)
                    TrainEmpty(
                      icon: Icons.train_outlined,
                      text: app.tr('No train is listed between these stations yet. If you know one, add it from "Add train / timing".', 'இந்த நிலையங்களுக்கிடையே இன்னும் ரயில் இல்லை. உங்களுக்குத் தெரிந்தால் "ரயில் / நேரம் சேர்" மூலம் சேர்க்கலாம்.'),
                    ),
                  if (!_loading && _err == null && _all.isNotEmpty && shown.isEmpty)
                    TrainEmpty(
                      icon: Icons.event_busy_rounded,
                      text: app.tr('No train runs on this day.', 'இந்த நாளில் ரயில் இல்லை.'),
                      action: TextButton(onPressed: () => setState(() => _allDays = true), child: Text(app.tr('Show all days', 'எல்லா நாட்களும் காட்டு'))),
                    ),
                  if (!_loading && shown.isNotEmpty) ...[
                    Padding(padding: const EdgeInsets.only(left: 4, bottom: 10), child: Text(app.tr('${shown.length} trains', '${shown.length} ரயில்கள்'), style: tts(13.5, weight: FontWeight.w800, color: kMuted))),
                    for (final t in shown) _card(t),
                  ],
                  _noticeBox(),
                  const SizedBox(height: 24),
                ]),
              ),
            ]),
          ),
        );
      },
    );
  }
}

// ===================================================================== STATION BOARD

class TrainBoardScreen extends StatefulWidget {
  final int stationId;
  final DateTime date;
  const TrainBoardScreen({super.key, required this.stationId, required this.date});

  @override
  State<TrainBoardScreen> createState() => _TrainBoardScreenState();
}

class _TrainBoardScreenState extends State<TrainBoardScreen> {
  late int _id = widget.stationId;
  late DateTime _date = widget.date;
  bool _departures = true;
  bool _allDays = false;
  List<Map<String, dynamic>> _board = [];
  bool _loading = true;
  String? _err;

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
      final r = await BusApi.get('/train/board?stationId=$_id');
      if (!mounted) return;
      setState(() {
        _board = tRows(r);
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

  Future<void> _pick() async {
    final id = await pickTrainStation(context, app.tr('Station', 'நிலையம்'));
    if (id == null) return;
    setState(() => _id = id);
    _load();
  }

  Widget _seg(String label, bool on, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: on ? kBrand : Colors.transparent, borderRadius: BorderRadius.circular(16)),
          child: Text(label, style: tts(14, weight: FontWeight.w800, color: on ? Colors.white : kInk)),
        ),
      ),
    );
  }

  Widget _card(Map<String, dynamic> t) {
    final dep = tS(t['dep']);
    final arr = tS(t['arr']);
    final time = _departures ? (dep.isEmpty ? arr : dep) : (arr.isEmpty ? dep : arr);
    final origin = tInt(t['isOrigin']) == 1;
    final last = tInt(t['isLast']) == 1;
    final line = _departures
        ? app.tr('To ${tT(t, 'destEn', 'destTa')}', '${tT(t, 'destEn', 'destTa')} நோக்கி')
        : app.tr('From ${tT(t, 'originEn', 'originTa')}', '${tT(t, 'originEn', 'originTa')} இலிருந்து');
    return TrainCard(
      t: t,
      middle: Row(children: [
        Text(time.isEmpty ? '--:--' : time, style: tts(26, weight: FontWeight.w900)),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: tts(13.5, weight: FontWeight.w700)),
            if (origin || last) Text(origin ? app.tr('Starts here', 'இங்கிருந்து தொடங்குகிறது') : app.tr('Ends here', 'இங்கு முடிகிறது'), style: tts(11.5, weight: FontWeight.w700, color: kBrand)),
            if (!origin && !last && dep.isNotEmpty && arr.isNotEmpty && dep != arr) Text(app.tr('Arr $arr • Dep $dep', 'வருகை $arr • புறப்பாடு $dep'), style: tts(11.5, color: kMuted)),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([app, trainRepo]),
      builder: (context, _) {
        final list = <Map<String, dynamic>>[];
        for (final t in _board) {
          if (_departures && tInt(t['isLast']) == 1) continue;
          if (!_departures && tInt(t['isOrigin']) == 1) continue;
          if (_allDays || tRunsOn(tS(t['runDays']), _date, tInt(t['dayNo']) ?? 1)) list.add(t);
        }
        return Scaffold(
          backgroundColor: _kBg,
          body: RefreshIndicator(
            onRefresh: _load,
            child: ListView(padding: EdgeInsets.zero, physics: const AlwaysScrollableScrollPhysics(), children: [
              _header(app.tr('Station board', 'நிலைய அட்டவணை'), trainRepo.name(_id)),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  GestureDetector(
                    onTap: _pick,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      decoration: BoxDecoration(color: kTintSoft, borderRadius: BorderRadius.circular(22), border: Border.all(color: kLine)),
                      child: Row(children: [
                        const TrainBubble(Icons.location_city_rounded, color: kBrand, size: 50),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(app.tr('Station', 'நிலையம்'), style: tts(12, color: kMuted, weight: FontWeight.w700)),
                            Text(trainRepo.name(_id), maxLines: 1, overflow: TextOverflow.ellipsis, style: tts(17, weight: FontWeight.w800)),
                          ]),
                        ),
                        const Icon(Icons.expand_more_rounded, color: kMuted),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(color: kTintSoft, borderRadius: BorderRadius.circular(20), border: Border.all(color: kLine)),
                    child: Row(children: [
                      _seg(app.tr('Departures', 'புறப்பாடு'), _departures, () => setState(() => _departures = true)),
                      _seg(app.tr('Arrivals', 'வருகை'), !_departures, () => setState(() => _departures = false)),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  TrainDateSeg(date: _date, onChanged: (d) => setState(() {
                        _date = d;
                        _allDays = false;
                      })),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilterChip(
                      selected: _allDays,
                      onSelected: (v) => setState(() => _allDays = v),
                      label: Text(app.tr('Show all days', 'எல்லா நாட்களும் காட்டு'), style: tts(12.5, weight: FontWeight.w700)),
                      selectedColor: kTint,
                      checkmarkColor: kBrand,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_loading) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
                  if (!_loading && _err != null) TrainEmpty(icon: Icons.cloud_off_rounded, text: _err!, action: TextButton(onPressed: _load, child: Text(app.tr('Try again', 'மீண்டும் முயற்சி')))),
                  if (!_loading && _err == null && list.isEmpty)
                    TrainEmpty(
                      icon: Icons.train_outlined,
                      text: _board.isEmpty
                          ? app.tr('No train is listed for this station yet.', 'இந்த நிலையத்துக்கு இன்னும் ரயில் இல்லை.')
                          : app.tr('No train on this day.', 'இந்த நாளில் ரயில் இல்லை.'),
                      action: _board.isEmpty ? null : TextButton(onPressed: () => setState(() => _allDays = true), child: Text(app.tr('Show all days', 'எல்லா நாட்களும் காட்டு'))),
                    ),
                  if (!_loading) for (final t in list) _card(t),
                  _noticeBox(),
                ]),
              ),
            ]),
          ),
        );
      },
    );
  }
}

// ===================================================================== FIND A TRAIN (number / name)

class TrainFindScreen extends StatefulWidget {
  const TrainFindScreen({super.key});

  @override
  State<TrainFindScreen> createState() => _TrainFindScreenState();
}

class _TrainFindScreenState extends State<TrainFindScreen> {
  final TextEditingController _q = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>> _found = [];
  bool _busy = false;
  bool _done = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    final q = v.trim();
    if (q.length < 2) {
      setState(() {
        _found = [];
        _done = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      setState(() => _busy = true);
      try {
        final r = await BusApi.get('/train/find?q=${Uri.encodeQueryComponent(q)}');
        if (!mounted) return;
        setState(() {
          _found = tRows(r);
          _busy = false;
          _done = true;
        });
      } catch (_) {
        if (mounted) setState(() => _busy = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final short = _q.text.trim().length < 2;
        return Scaffold(
          backgroundColor: _kBg,
          body: ListView(padding: EdgeInsets.zero, children: [
            _header(app.tr('Find a train', 'ரயில் தேடு'), app.tr('Search by train number or name', 'ரயில் எண் அல்லது பெயரால் தேடுங்கள்')),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TextField(
                  controller: _q,
                  onChanged: _onChanged,
                  textInputAction: TextInputAction.search,
                  style: tts(16, weight: FontWeight.w700),
                  decoration: InputDecoration(
                    hintText: app.tr('Train number or name', 'ரயில் எண் அல்லது பெயர்'),
                    prefixIcon: const Icon(Icons.search_rounded, color: kBrand),
                    filled: true,
                    fillColor: kTintSoft,
                    contentPadding: const EdgeInsets.symmetric(vertical: 16),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 14),
                if (_busy) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
                if (!_busy && short) TrainEmpty(icon: Icons.confirmation_number_outlined, text: app.tr('Type at least 2 letters or the train number.', 'குறைந்தது 2 எழுத்துகள் அல்லது ரயில் எண்ணை உள்ளிடவும்.')),
                if (!_busy && !short && _done && _found.isEmpty) TrainEmpty(icon: Icons.search_off_rounded, text: app.tr('No train found.', 'ரயில் கிடைக்கவில்லை.')),
                if (!_busy && !short)
                  for (final t in _found)
                    TrainCard(
                      t: t,
                      middle: Text('${tT(t, 'originEn', 'originTa')}  →  ${tT(t, 'destEn', 'destTa')}', maxLines: 2, overflow: TextOverflow.ellipsis, style: tts(14, weight: FontWeight.w700)),
                    ),
              ]),
            ),
          ]),
        );
      },
    );
  }
}

// ===================================================================== TRAIN DETAIL

class TrainDetailScreen extends StatefulWidget {
  final int trainId;
  const TrainDetailScreen({super.key, required this.trainId});

  @override
  State<TrainDetailScreen> createState() => _TrainDetailScreenState();
}

class _TrainDetailScreenState extends State<TrainDetailScreen> {
  Map<String, dynamic>? _train;
  List<Map<String, dynamic>> _stops = [];
  bool _loading = true;
  String? _err;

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
      final r = await BusApi.get('/train/${widget.trainId}') as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _train = r['train'] is Map ? Map<String, dynamic>.from(r['train'] as Map) : null;
        _stops = tRows(r['stops']);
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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final t = _train;
        return Scaffold(
          backgroundColor: _kBg,
          body: RefreshIndicator(
            onRefresh: _load,
            child: ListView(padding: EdgeInsets.zero, physics: const AlwaysScrollableScrollPhysics(), children: [
              _header(t == null ? app.tr('Train', 'ரயில்') : tT(t, 'nameEn', 'nameTa'), t == null ? '' : '${tS(t['trainNo'])} • ${tS(t['trainType'])}'),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: _loading
                    ? const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
                    : (_err != null || t == null)
                        ? TrainEmpty(icon: Icons.cloud_off_rounded, text: _err ?? app.tr('This train is not available.', 'இந்த ரயில் கிடைக்கவில்லை.'), action: TextButton(onPressed: _load, child: Text(app.tr('Try again', 'மீண்டும் முயற்சி'))))
                        : _body(t),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _body(Map<String, dynamic> t) {
    final rd = tS(t['runDays']);
    final note = tT(t, 'noteEn', 'noteTa');
    final days = <String>[];
    for (var i = 0; i < 7 && rd.length == 7; i++) {
      if (rd[i] == '1') days.add(tDayLong[i]);
    }
    final daily = rd == '1111111';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SoftCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(app.tr('Runs on', 'ஓடும் நாட்கள்'), style: tts(12, weight: FontWeight.w800, color: kMuted)),
          const SizedBox(height: 8),
          TrainDaysDots(rd),
          const SizedBox(height: 8),
          Text(daily ? app.tr('Daily', 'தினமும்') : days.join(', '), style: tts(14, weight: FontWeight.w700)),
          if (note.isNotEmpty) ...[const SizedBox(height: 10), Text(note, style: tts(12.5, color: kMuted, height: 1.4))],
        ]),
      ),
      TrainSection(app.tr('Stops (${_stops.length})', 'நிறுத்தங்கள் (${_stops.length})')),
      for (var i = 0; i < _stops.length; i++) _stopRow(i),
      _noticeBox(),
      if (trainRepo.liveUrl.isNotEmpty) ...[const SizedBox(height: 14), _liveBtn(trainRepo.liveUrl)],
    ]);
  }

  Widget _stopRow(int i) {
    final s = _stops[i];
    final first = i == 0;
    final last = i == _stops.length - 1;
    final arr = tS(s['arr']);
    final dep = tS(s['dep']);
    final day = tInt(s['dayNo']) ?? 1;
    final km = tInt(s['distanceKm']);
    final end = first || last;
    final times = first
        ? (dep.isEmpty ? '' : app.tr('Dep $dep', 'புறப்பாடு $dep'))
        : last
            ? (arr.isEmpty ? '' : app.tr('Arr $arr', 'வருகை $arr'))
            : (arr.isNotEmpty && dep.isNotEmpty && arr != dep ? '$arr  →  $dep' : (arr.isNotEmpty ? arr : dep));
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 28,
          child: Column(children: [
            Expanded(child: Container(width: 2.5, color: first ? Colors.transparent : kBrand.withAlpha(70))),
            Container(
              width: end ? 16 : 11,
              height: end ? 16 : 11,
              decoration: BoxDecoration(color: end ? kBrand : Colors.white, shape: BoxShape.circle, border: Border.all(color: kBrand, width: 2.2)),
            ),
            Expanded(child: Container(width: 2.5, color: last ? Colors.transparent : kBrand.withAlpha(70))),
          ]),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tT(s, 'nameEn', 'nameTa'), style: tts(14.5, weight: end ? FontWeight.w800 : FontWeight.w600)),
                  Text(tS(s['code']) + (km != null ? ' • $km km' : ''), style: tts(11, color: kMuted)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(times, style: tts(14, weight: FontWeight.w800)),
                if (day > 1) Text(app.tr('Day $day', 'நாள் $day'), style: tts(10.5, weight: FontWeight.w800, color: kRed)),
              ]),
            ]),
          ),
        ),
      ]),
    );
  }
}
