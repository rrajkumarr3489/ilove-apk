import 'package:flutter/material.dart';

import '../app_state.dart';
import '../new_header.dart';
import '../theme.dart';
import 'bus_models.dart';
import 'bus_repo.dart';
import 'bus_widgets.dart';
import 'place_picker_screen.dart';
import 'route_detail_screen.dart';

/// Bus-stand board: every bus that leaves a place on one day, with where it goes.
class DeparturesScreen extends StatefulWidget {
  final int placeId;

  const DeparturesScreen({super.key, required this.placeId});

  @override
  State<DeparturesScreen> createState() => _DeparturesScreenState();
}

class _DeparturesScreenState extends State<DeparturesScreen> {
  late int _placeId;
  DateTime _date = dayOnly(DateTime.now());
  bool _fromNow = true;

  @override
  void initState() {
    super.initState();
    _placeId = widget.placeId;
  }

  int get _maxDays => int.tryParse(repo.settings['Bus.SearchDaysAhead'] ?? '') ?? 14;

  Future<void> _pickPlace() async {
    final p = await Navigator.push<Place>(
      context,
      MaterialPageRoute(builder: (_) => PlacePickerScreen(title: app.tr('Choose bus stand / town', 'நிலையம் / ஊரைத் தேர்வு செய்'))),
    );
    if (p != null) setState(() => _placeId = p.id);
  }

  void _shift(int d) => setState(() => _date = _date.add(Duration(days: d)));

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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: busListen,
      builder: (context, _) {
        final now = DateTime.now();
        final today = dayOnly(now);
        final isToday = sameDay(_date, today);
        final after = (_fromNow && isToday) ? now.hour * 60 + now.minute : null;
        final list = repo.departures(placeId: _placeId, date: _date, afterMin: after);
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
                      eyebrow: app.tr('LOCAL TRAVEL', 'உள்ளூர் பயணம்'),
                      title: app.tr('Bus stand board', 'பேருந்து நிலைய பலகை'),
                      subtitle: app.tr('Buses leaving from one place', 'ஒரு இடத்திலிருந்து புறப்படும் பேருந்துகள்'),
                      place: app.tr('Aruppukottai', 'அருப்புக்கோட்டை'),
                      asset: 'bus',
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          GestureDetector(
                            onTap: _pickPlace,
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: kNxBorder, width: 1.5)),
                              child: Row(
                                children: [
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(color: kNxSoft, borderRadius: BorderRadius.circular(16)),
                                    child: const Icon(Icons.departure_board_rounded, color: kNxNavy, size: 25),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(app.tr('Buses leaving from', 'புறப்படும் இடம்'), style: ts(bs(14), color: kNxMuted, weight: FontWeight.w600)),
                                        Text(repo.placeName(_placeId), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(bs(19), weight: FontWeight.w800, color: kNxInk)),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.expand_more_rounded, color: kNxGold, size: 28),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          _dateStrip(isToday, canPrev, canNext),
                          if (isToday) ...[
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                NxChip(app.tr('From now', 'இப்போதிலிருந்து'), selected: _fromNow, onTap: () => setState(() => _fromNow = true)),
                                const SizedBox(width: 12),
                                NxChip(app.tr('Whole day', 'நாள் முழுவதும்'), selected: !_fromNow, onTap: () => setState(() => _fromNow = false)),
                              ],
                            ),
                          ],
                          const SizedBox(height: 16),
                          if (list.isEmpty)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(10, 24, 10, 10),
                              child: Column(
                                children: [
                                  Container(
                                    width: 74,
                                    height: 74,
                                    decoration: BoxDecoration(color: kNxSoft, shape: BoxShape.circle, border: Border.all(color: kNxBorder)),
                                    child: const Icon(Icons.departure_board_rounded, color: kNxNavy, size: 34),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(app.tr('No buses', 'பேருந்துகள் இல்லை'), textAlign: TextAlign.center, style: ts(18, weight: FontWeight.w800, color: kNxInk)),
                                  const SizedBox(height: 6),
                                  Text(app.tr('No bus leaves from here at this time.', 'இந்த நேரத்தில் இங்கிருந்து பேருந்து புறப்படவில்லை.'), textAlign: TextAlign.center, style: ts(14, color: kNxMuted)),
                                ],
                              ),
                            )
                          else
                            for (final x in list) _Row(result: x, placeId: _placeId),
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
}

class _Row extends StatelessWidget {
  final BusResult result;
  final int placeId;

  const _Row({required this.result, required this.placeId});

  @override
  Widget build(BuildContext context) {
    final b = result;
    final r = b.route;
    final cancelled = b.status == 'Cancelled';
    final via = viaText(b.viaIds, max: 3);
    final clock = fmtClock(b.departsMin);
    final i = clock.lastIndexOf(' ');
    final main = i < 0 ? clock : clock.substring(0, i);
    final ap = i < 0 ? '' : clock.substring(i + 1);
    return Opacity(
      opacity: cancelled ? 0.6 : 1,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26), border: Border.all(color: kNxBorder, width: 1.5)),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => RouteDetailScreen(routeId: r.id, tripId: b.trip.id, date: b.serviceDate, boardId: placeId),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 88,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(color: kNxSoft, borderRadius: BorderRadius.circular(20)),
                    child: Column(
                      children: [
                        Text(main, style: ts(23, weight: FontWeight.w800, color: kNxInk).copyWith(decoration: cancelled ? TextDecoration.lineThrough : null)),
                        Text(ap, style: ts(13, weight: FontWeight.w700, color: kNxGoldDark)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(repo.placeName(b.toPlaceId), maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(bs(19), weight: FontWeight.w800, color: kNxInk, height: 1.2)),
                        if (via.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text('${app.tr('via', 'வழி')} $via', style: ts(bs(14), color: kNxMuted)),
                          ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (r.typeId != null) Pill(typeName(r.typeId), color: typeColor(r.typeId)),
                            if (b.trip.platform.isNotEmpty) Pill('${app.tr('Platform', 'நடைமேடை')} ${b.trip.platform}', color: kMuted),
                            StatusBadge(b.status, delay: b.delay),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Padding(padding: EdgeInsets.only(top: 12), child: Icon(Icons.chevron_right_rounded, color: kNxGold, size: 30)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
