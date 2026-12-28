import 'package:flutter/material.dart';

import '../app_state.dart';
import '../new_header.dart';
import '../theme.dart';
import 'bus_models.dart';
import 'bus_repo.dart';
import 'bus_widgets.dart';
import 'route_detail_screen.dart';

/// List of buses for From -> To (and optional Via) on one day.
class BusResultsScreen extends StatefulWidget {
  final int fromId;
  final int toId;
  final int? viaId;
  final DateTime date;

  const BusResultsScreen({
    super.key,
    required this.fromId,
    required this.toId,
    required this.viaId,
    required this.date,
  });

  @override
  State<BusResultsScreen> createState() => _BusResultsScreenState();
}

class _BusResultsScreenState extends State<BusResultsScreen> {
  late DateTime _date;
  bool _fromNow = true;

  @override
  void initState() {
    super.initState();
    _date = dayOnly(widget.date);
  }

  int get _maxDays => int.tryParse(repo.settings['Bus.SearchDaysAhead'] ?? '') ?? 14;

  SavedSearch get _saved => SavedSearch(widget.fromId, widget.toId, widget.viaId);

  void _shift(int days) => setState(() => _date = _date.add(Duration(days: days)));

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: busListen,
      builder: (context, _) {
        final now = DateTime.now();
        final today = dayOnly(now);
        final isToday = sameDay(_date, today);
        final after = (_fromNow && isToday) ? now.hour * 60 + now.minute : null;
        final results = repo.search(
          fromId: widget.fromId,
          toId: widget.toId,
          viaId: widget.viaId,
          date: _date,
          afterMin: after,
        );
        final fav = repo.isFavSearch(_saved);
        final canPrev = _date.isAfter(today);
        final canNext = _date.isBefore(today.add(Duration(days: _maxDays)));
        return Scaffold(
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
                      title: '',
                      titleWidget: _routeTitle(),
                      subtitle: app.tr('Search results', 'தேடல் முடிவுகள்'),
                      place: app.tr('Aruppukottai', 'அருப்புக்கோட்டை'),
                      asset: 'bus',
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _dateStrip(isToday, canPrev, canNext),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              if (isToday) ...[
                                NxChip(app.tr('From now', 'இப்போது முதல்'), selected: _fromNow, onTap: () => setState(() => _fromNow = true)),
                                const SizedBox(width: 12),
                                NxChip(app.tr('Whole day', 'முழு நாள்'), selected: !_fromNow, onTap: () => setState(() => _fromNow = false)),
                              ],
                              const Spacer(),
                              GestureDetector(
                                onTap: () => repo.toggleFavSearch(_saved),
                                child: Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: kNxBorder, width: 1.5)),
                                  child: Icon(fav ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: fav ? kRed : kNxGold, size: 25),
                                ),
                              ),
                            ],
                          ),
                          if (widget.viaId != null) ...[
                            const SizedBox(height: 12),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                decoration: BoxDecoration(color: kNxSoft, borderRadius: BorderRadius.circular(30), border: Border.all(color: kNxBorder)),
                                child: Row(mainAxisSize: MainAxisSize.min, children: [
                                  const Icon(Icons.alt_route, size: 17, color: kNxNavy),
                                  const SizedBox(width: 6),
                                  Text('${app.tr('Via', 'வழி')}: ${repo.placeName(widget.viaId!)}', style: ts(bs(14.5), weight: FontWeight.w800, color: kNxNavy)),
                                ]),
                              ),
                            ),
                          ],
                          NxSectionHead(app.tr('Available buses', 'கிடைக்கும் பேருந்துகள்'), padding: const EdgeInsets.fromLTRB(0, 24, 0, 6)),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(app.tr('${results.length} bus(es) found', '${results.length} பேருந்து(கள்) கிடைத்தன'), style: ts(bs(15), color: kNxMuted)),
                          ),
                          if (results.isEmpty)
                            _empty(isToday, canNext)
                          else ...[
                            for (final x in results) _ResultCard(result: x),
                            _footer(),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// "o From" and "pin To" on two lines, big.
  Widget _routeTitle() {
    final st = ts(app.lang == 'ta' ? 25 : 27, weight: FontWeight.w800, color: kNxInk, height: 1.2);
    Widget line(Widget icon, String name) => Row(
          children: [
            icon,
            const SizedBox(width: 10),
            Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: st)),
          ],
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        line(Container(width: 17, height: 17, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kNxGold, width: 3.5))), repo.placeName(widget.fromId)),
        const SizedBox(height: 4),
        line(const Icon(Icons.location_on_outlined, size: 22, color: kNxGold), repo.placeName(widget.toId)),
      ],
    );
  }

  Future<void> _pickDate() async {
    final today = dayOnly(DateTime.now());
    final d = await showDatePicker(context: context, initialDate: _date.isBefore(today) ? today : _date, firstDate: today, lastDate: today.add(Duration(days: _maxDays)));
    if (d != null) setState(() => _date = dayOnly(d));
  }

  Widget _dateStrip(bool isToday, bool canPrev, bool canNext) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26), border: Border.all(color: kNxBorder, width: 1.5)),
      child: Row(
        children: [
          IconButton(icon: const Icon(Icons.chevron_left_rounded, size: 30), color: kNxInk, disabledColor: const Color(0xFFC4CAD4), onPressed: canPrev ? () => _shift(-1) : null),
          Expanded(
            child: GestureDetector(
              onTap: _pickDate,
              child: Text(
                isToday ? '${app.tr('Today', 'இன்று')} · ${fmtDate(_date)}' : fmtDate(_date),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ts(bs(19), weight: FontWeight.w600, color: kNxInk),
              ),
            ),
          ),
          IconButton(icon: const Icon(Icons.chevron_right_rounded, size: 30), color: kNxInk, disabledColor: const Color(0xFFC4CAD4), onPressed: canNext ? () => _shift(1) : null),
          IconButton(icon: const Icon(Icons.calendar_month_rounded, size: 28), color: kNxInk, onPressed: _pickDate),
        ],
      ),
    );
  }

  Widget _footer() {
    final text = app.tr(repo.settings['Bus.DisclaimerEn'] ?? '', repo.settings['Bus.DisclaimerTa'] ?? '');
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(text, textAlign: TextAlign.center, style: ts(12.5, color: kNxMuted, height: 1.4)),
    );
  }

  Widget _empty(bool isToday, bool canNext) {
    final hints = <String>[];
    if (widget.viaId != null) {
      hints.add(app.tr('Remove the via stop to see more buses.', 'வழி இடத்தை நீக்கினால் மேலும் பேருந்துகள் தெரியும்.'));
    }
    return EmptyState(
      icon: Icons.directions_bus_outlined,
      title: app.tr('No buses found', 'பேருந்துகள் எதுவும் இல்லை'),
      message: hints.isEmpty
          ? app.tr('No bus is listed for this day and time.', 'இந்த நாள், நேரத்திற்கு பேருந்து பட்டியலில் இல்லை.')
          : hints.join(' '),
      action: Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: [
          if (isToday && _fromNow)
            OutlinedButton(
              onPressed: () => setState(() => _fromNow = false),
              child: Text(app.tr('Show whole day', 'நாள் முழுவதும் காட்டு')),
            ),
          if (canNext)
            FilledButton(
              onPressed: () => _shift(1),
              child: Text(app.tr('Check next day', 'அடுத்த நாள் பார்')),
            ),
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  final BusResult result;

  const _ResultCard({required this.result});

  /// "10:30 AM" -> big "10:30" with a small "AM".
  Widget _time(String clock, {bool strike = false, String extra = ''}) {
    final i = clock.lastIndexOf(' ');
    final main = i < 0 ? clock : clock.substring(0, i);
    final ap = i < 0 ? '' : clock.substring(i + 1);
    final deco = strike ? TextDecoration.lineThrough : null;
    return RichText(
      text: TextSpan(
        style: ts(30, weight: FontWeight.w700, color: kNxInk).copyWith(decoration: deco),
        children: [
          TextSpan(text: main),
          TextSpan(text: ' $ap', style: ts(13, weight: FontWeight.w700, color: kNxMuted).copyWith(decoration: deco)),
          if (extra.isNotEmpty) TextSpan(text: ' $extra', style: ts(12, weight: FontWeight.w700, color: kNxGoldDark)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final b = result;
    final r = b.route;
    final cancelled = b.status == 'Cancelled';
    final arriveDay = b.arrivesMin ~/ 1440;
    final via = viaText(b.viaIds);
    final tag = b.trip.tag(app.lang);
    final fav = repo.isFavTrip(b.trip.id);
    final typeLabel = r.typeId != null ? typeName(r.typeId) : '';
    final kind = [typeLabel, r.routeNo].where((e) => e.isNotEmpty).join('  ');
    final now = DateTime.now();
    final mins = b.departsMin - (now.hour * 60 + now.minute);
    final soon = !cancelled && sameDay(b.serviceDate, dayOnly(now)) && mins >= 0 && mins <= 120;
    final hasPills = b.trip.platform.isNotEmpty || b.fare != null || const ['Cancelled', 'Delayed', 'Diverted', 'Info'].contains(b.status) || soon || b.durationMin > 0;
    return Opacity(
      opacity: cancelled ? 0.6 : 1,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: kNxBorder, width: 1.5),
          boxShadow: const [BoxShadow(color: Color(0x0F1D5282), blurRadius: 10, offset: Offset(0, 3))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => RouteDetailScreen(
                  routeId: r.id,
                  tripId: b.trip.id,
                  date: b.serviceDate,
                  boardId: b.fromPlaceId,
                  alightId: b.toPlaceId,
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Image.asset('assets/icons/home/bus.webp', width: 54, height: 54, fit: BoxFit.contain, errorBuilder: (c, e, s) => const Icon(Icons.directions_bus_rounded, size: 40, color: kNxNavy)),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${repo.placeName(b.fromPlaceId)} → ${repo.placeName(b.toPlaceId)}', maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(bs(19), weight: FontWeight.w800, color: kNxInk, height: 1.2)),
                            if (kind.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(kind, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(bs(15), color: kNxMuted)),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: Icon(fav ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: fav ? kRed : kNxGold, size: 28),
                        onPressed: () => repo.toggleFavTrip(b.trip.id),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _time(fmtClock(b.departsMin), strike: cancelled),
                      const SizedBox(width: 14),
                      const Icon(Icons.arrow_forward_rounded, size: 22, color: kNxMuted),
                      const SizedBox(width: 14),
                      Expanded(child: Align(alignment: Alignment.centerLeft, child: _time(fmtClock(b.arrivesMin), extra: arriveDay > 0 ? '+$arriveDay' : ''))),
                      const Icon(Icons.chevron_right_rounded, color: kNxGold, size: 30),
                    ],
                  ),
                  if (hasPills)
                    Padding(
                      padding: const EdgeInsets.only(top: 10, right: 8),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (soon) Pill(mins == 0 ? app.tr('Now', 'இப்போது') : app.tr('in $mins min', '$mins நிமிடத்தில்'), color: kGreen),
                          if (b.durationMin > 0) Pill(fmtDur(b.durationMin), color: kMuted, icon: Icons.schedule_rounded),
                          if (b.trip.platform.isNotEmpty) Pill('${app.tr('Platform', 'நடைமேடை')} ${b.trip.platform}', color: kMuted),
                          if (b.fare != null) Pill(fmtFare(b.fare), color: kGreen, icon: Icons.payments_outlined),
                          StatusBadge(b.status, delay: b.delay),
                        ],
                      ),
                    ),
                  if (via.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8, right: 8),
                      child: Text('${app.tr('via', 'வழி')} $via', style: ts(bs(14), color: kNxMuted, height: 1.35)),
                    ),
                  if (tag.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4, right: 8),
                      child: Text(tag, style: ts(bs(14), color: kNxNavy, weight: FontWeight.w700)),
                    ),
                  if (b.notice != null && b.notice!.msg(app.lang).isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4, right: 8),
                      child: Text(b.notice!.msg(app.lang), style: ts(bs(14), color: const Color(0xFFB26A00), height: 1.35)),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
