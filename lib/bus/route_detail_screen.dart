import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../app_state.dart';
import '../new_header.dart';
import '../theme.dart';
import '../ui.dart';
import 'bus_models.dart';
import 'bus_repo.dart';
import 'bus_submit_screens.dart';
import 'bus_widgets.dart';
import 'maps_util.dart';

/// One bus line: every stop with its time, trip chooser, notices and a map.
class RouteDetailScreen extends StatefulWidget {
  final int routeId;
  final int? tripId;
  final DateTime date;
  final int? boardId;
  final int? alightId;

  const RouteDetailScreen({
    super.key,
    required this.routeId,
    this.tripId,
    required this.date,
    this.boardId,
    this.alightId,
  });

  @override
  State<RouteDetailScreen> createState() => _RouteDetailScreenState();
}

class _RouteDetailScreenState extends State<RouteDetailScreen> {
  int? _tripId;
  bool _map = false;

  @override
  void initState() {
    super.initState();
    _tripId = widget.tripId;
  }

  Trip? _selected(List<Trip> running, List<Trip> all) {
    for (final t in all) {
      if (t.id == _tripId) return t;
    }
    if (running.isNotEmpty) return running.first;
    return all.isEmpty ? null : all.first;
  }

  String _copyText(BusRoute r, List<RouteStop> stops, Trip? t) {
    final sb = StringBuffer();
    sb.writeln('${routeTitle(r)}  (${typeName(r.typeId)} ${r.routeNo})'.trim());
    sb.writeln(fmtDate(widget.date));
    for (final s in stops) {
      final time = t == null ? '' : '${fmtClock(t.departMin + s.offset)}  ';
      sb.writeln('$time${repo.placeName(s.placeId)}');
    }
    sb.write('I Love APK');
    return sb.toString();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: busListen,
      builder: (context, _) {
        final r = repo.routes[widget.routeId];
        if (r == null) {
          return Scaffold(
            backgroundColor: kNxBg,
            body: Column(
              children: [
                const NxTopBar(),
                Expanded(
                  child: EmptyState(
                    icon: Icons.directions_bus_outlined,
                    title: app.tr('This route is not available any more', 'இந்தப் பாதை இப்போது இல்லை'),
                  ),
                ),
              ],
            ),
          );
        }
        final all = repo.tripsByRoute[r.id] ?? <Trip>[];
        final running = all.where((t) => t.runsOn(widget.date)).toList();
        final sel = _selected(running, all);
        final stops = repo.fullStops(r);
        final notices = repo.noticesForRoute(r.id, widget.date);
        final fav = repo.isFavRoute(r.id);

        int bi = -1;
        int ai = -1;
        if (widget.boardId != null) {
          final fb = repo.family(widget.boardId!);
          for (var i = 0; i < stops.length && bi < 0; i++) {
            if (fb.contains(stops[i].placeId)) bi = i;
          }
          if (bi >= 0 && widget.alightId != null) {
            final fa = repo.family(widget.alightId!);
            for (var j = bi + 1; j < stops.length && ai < 0; j++) {
              if (fa.contains(stops[j].placeId)) ai = j;
            }
          }
        }

        return Scaffold(
          backgroundColor: kNxBg,
          body: Column(
            children: [
              const NxTopBar(),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 28),
                  children: [
                    NxHero(
                      eyebrow: app.tr('Local travel', 'உள்ளூர் பயணம்'),
                      title: app.tr('Bus details', 'பேருந்து விவரம்'),
                      subtitle: routeTitle(r),
                      place: app.tr('Aruppukottai', 'அருப்புக்கோட்டை'),
                      asset: 'bus',
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _header(r, sel, fav, () async {
                            await Clipboard.setData(ClipboardData(text: _copyText(r, stops, sel)));
                            if (context.mounted) showMsg(context, app.tr('Copied. You can paste it in WhatsApp.', 'நகலெடுக்கப்பட்டது. WhatsApp-ல் ஒட்டலாம்.'));
                          }),
                          if (notices.isNotEmpty) const SizedBox(height: 12),
                          for (final n in notices) NoticeTile(n),
                          _tripChips(running, all, sel, r),
                          NxSectionHead(app.tr('Journey stops', 'பயண நிறுத்தங்கள்'), padding: const EdgeInsets.fromLTRB(0, 22, 0, 12)),
                          Row(
                            children: [
                              NxChip(app.tr('Stops', 'நிறுத்தங்கள்'), selected: !_map, onTap: () => setState(() => _map = false)),
                              const SizedBox(width: 12),
                              NxChip(app.tr('Map', 'வரைபடம்'), selected: _map, onTap: () => setState(() => _map = true)),
                            ],
                          ),
                          const SizedBox(height: 14),
                          if (_map) _mapView(stops) else _timeline(stops, sel, bi, ai),
                          const SizedBox(height: 14),
                          NxButton(app.tr('Add a timing for this bus', 'நேரம் சேர்க்க'), onTap: () => openAddTiming(context, r.id)),
                          if (r.notes(app.lang).isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 14),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: kNxBorder, width: 1.5)),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Icons.info_outline_rounded, color: kNxNavy, size: 22),
                                    const SizedBox(width: 10),
                                    Expanded(child: Text(r.notes(app.lang), style: ts(bs(14.5), color: kNxMuted, height: 1.4))),
                                  ],
                                ),
                              ),
                            ),
                          if ((repo.settings['Bus.DisclaimerEn'] ?? '').isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 16),
                              child: Text(app.tr(repo.settings['Bus.DisclaimerEn'] ?? '', repo.settings['Bus.DisclaimerTa'] ?? ''), style: ts(12.5, color: kNxMuted, height: 1.4)),
                            ),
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

  /// Big card: route number + type, save and share buttons, departure time, and the small facts.
  Widget _header(BusRoute r, Trip? sel, bool fav, VoidCallback onShare) {
    final operatorName = r.operatorName(app.lang);
    final title = [r.routeNo, typeName(r.typeId)].where((e) => e.isNotEmpty).join(' ');
    final facts = <Widget>[
      if (r.duration > 0) Pill(fmtDur(r.duration), color: kNxMuted, icon: Icons.schedule_rounded),
      if (r.fareTotal != null) Pill(fmtFare(r.fareTotal), color: kGreen, icon: Icons.payments_outlined),
      if (r.distanceKm != null) Pill('${r.distanceKm!.toStringAsFixed(0)} km', color: kNxMuted, icon: Icons.route_rounded),
      if (operatorName.isNotEmpty) Pill(operatorName, color: kNxMuted),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 10, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: kNxBorder, width: 1.5),
        boxShadow: const [BoxShadow(color: Color(0x0F1D5282), blurRadius: 10, offset: Offset(0, 3))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title.isEmpty ? routeTitle(r) : title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(bs(27), weight: FontWeight.w700, color: kNxInk, height: 1.2))),
              IconButton(
                icon: Icon(fav ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: fav ? kRed : kNxGold, size: 30),
                tooltip: app.tr('Save', 'சேமி'),
                onPressed: () => repo.toggleFavRoute(r.id),
              ),
              IconButton(icon: const Icon(Icons.share_outlined, color: kNxInk, size: 27), tooltip: app.tr('Copy', 'நகலெடு'), onPressed: onShare),
            ],
          ),
          if (sel != null) ...[
            const SizedBox(height: 4),
            Text(app.tr('Departure time', 'புறப்படும் நேரம்'), style: ts(bs(16), color: kNxMuted)),
            const SizedBox(height: 2),
            Text(fmtClock(sel.departMin), style: ts(42, weight: FontWeight.w700, color: kNxInk, height: 1.15)),
          ],
          if (facts.isNotEmpty) ...[
            const SizedBox(height: 10),
            Padding(padding: const EdgeInsets.only(right: 10), child: Wrap(spacing: 6, runSpacing: 6, children: facts)),
          ],
        ],
      ),
    );
  }

  /// Other departures of this bus: small time choices (shown only when there is more than one).
  Widget _tripChips(List<Trip> running, List<Trip> all, Trip? sel, BusRoute r) {
    final list = running.isNotEmpty ? running : all;
    if (list.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(app.tr('No trips are listed for this route.', 'இந்தப் பாதைக்கு நேரங்கள் பட்டியலில் இல்லை.'), style: ts(14, color: kNxMuted)),
      );
    }
    if (list.length < 2 && running.isNotEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NxSectionHead(app.tr('Departure from ${repo.placeName(r.fromId)}', '${repo.placeName(r.fromId)} புறப்பாடு'), size: 17, padding: const EdgeInsets.fromLTRB(0, 20, 0, 10)),
        if (running.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
                app.tr('No bus on ${fmtDate(widget.date)}. These are the other days\' timings.', '${fmtDate(widget.date)} அன்று பேருந்து இல்லை. மற்ற நாட்களின் நேரங்கள் இவை.'),
                style: ts(13, color: kNxMuted)),
          ),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final t in list)
              GestureDetector(
                onTap: () => setState(() => _tripId = t.id),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: sel != null && sel.id == t.id ? kNxSoft : Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: sel != null && sel.id == t.id ? kNxNavy.withAlpha(90) : kNxBorder, width: 1.5),
                  ),
                  child: Text(fmtClock(t.departMin), style: ts(16, weight: sel != null && sel.id == t.id ? FontWeight.w800 : FontWeight.w600, color: kNxNavy)),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _timeline(List<RouteStop> stops, Trip? t, int bi, int ai) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 14, 6),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28), border: Border.all(color: kNxBorder, width: 1.5)),
      child: Column(
        children: [
          for (var i = 0; i < stops.length; i++) _stopRow(stops, i, t, bi, ai),
        ],
      ),
    );
  }

  Widget _stopRow(List<RouteStop> stops, int i, Trip? t, int bi, int ai) {
    final s = stops[i];
    final first = i == 0;
    final last = i == stops.length - 1;
    final isBoard = i == bi;
    final isAlight = i == ai;
    final dim = bi >= 0 && ai >= 0 && (i < bi || i > ai);
    final strong = first || last || isBoard || isAlight;
    final Color dot = last ? kNxGold : kNxNavy;
    String time = '--';
    if (t != null) {
      final m = t.departMin + s.offset;
      time = fmtClock(m);
      if (m >= 1440) time = '$time +${m ~/ 1440}';
    }
    final kind = first ? app.tr('Start', 'தொடக்கம்') : (last ? app.tr('End', 'முடிவு') : app.tr('Via', 'வழி'));
    final fare = (s.fare != null && !first && s.fare! > 0) ? '  ·  ${fmtFare(s.fare)}' : '';
    return Opacity(
      opacity: dim ? 0.5 : 1,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 86,
              child: Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Text(time, style: ts(bs(16), weight: FontWeight.w800, color: kNxInk)),
              ),
            ),
            SizedBox(
              width: 26,
              child: Column(
                children: [
                  Container(
                    width: 18,
                    height: 18,
                    margin: const EdgeInsets.only(top: 1),
                    decoration: BoxDecoration(
                      color: strong ? dot : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: dot, width: 3),
                    ),
                  ),
                  if (!last)
                    Expanded(
                      child: Container(width: 2.5, decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kNxNavy, Color(0xFFD9B35A)]))),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(left: 10, bottom: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(repo.placeName(s.placeId), style: ts(bs(19), weight: FontWeight.w700, color: kNxInk, height: 1.2)),
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('$kind$fare', style: ts(bs(14), color: kNxMuted)),
                        if (isBoard) Pill(app.tr('Board here', 'இங்கு ஏறவும்'), color: kNxNavy, filled: true),
                        if (isAlight) Pill(app.tr('Get down here', 'இங்கு இறங்கவும்'), color: kNxNavy, filled: true),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mapView(List<RouteStop> stops) {
    final points = <LatLng>[];
    final markers = <Marker>[];
    for (var i = 0; i < stops.length; i++) {
      final p = repo.coordOf(stops[i].placeId);
      if (p == null) continue;
      points.add(p);
      final first = i == 0;
      final last = i == stops.length - 1;
      markers.add(Marker(
        point: p,
        width: 30,
        height: 30,
        child: Container(
          decoration: BoxDecoration(
            color: first ? kNxNavy : (last ? kNxGold : kNxNavy),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
          ),
          child: Center(
            child: Text('${i + 1}', style: ts(12, weight: FontWeight.w800, color: Colors.white)),
          ),
        ),
      ));
    }
    if (points.length < 2) {
      return SoftCard(
        child: Column(
          children: [
            const Icon(Icons.map_rounded, color: kMuted, size: 36),
            const SizedBox(height: 8),
            Text(
              app.tr('The map needs locations for the places on this route. They are added by the admin.',
                  'இந்தப் பாதையின் இடங்களுக்கு வரைபட இடம் தேவை. அவை நிர்வாகியால் சேர்க்கப்படும்.'),
              textAlign: TextAlign.center,
              style: ts(13.5, color: kMuted, height: 1.4),
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: SizedBox(
            height: 340,
            child: Stack(
              children: [
                FlutterMap(
                  options: MapOptions(
                    initialCenter: points.first,
                    initialZoom: 9,
                    initialCameraFit: CameraFit.bounds(
                      bounds: LatLngBounds.fromPoints(points),
                      padding: const EdgeInsets.all(44),
                    ),
                  ),
                  children: [
                    TileLayer(urlTemplate: kTileUrl, userAgentPackageName: kTileAgent),
                    PolylineLayer(polylines: [Polyline(points: points, strokeWidth: 4, color: kNxNavy)]),
                    MarkerLayer(markers: markers),
                  ],
                ),
                Positioned(
                  left: 6,
                  bottom: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    color: Colors.white70,
                    child: Text('© OpenStreetMap contributors', style: ts(10, color: kMuted)),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: kNxNavy, side: const BorderSide(color: kNxBorder, width: 1.5), padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
            onPressed: () => openDirections(context, points),
            icon: const Icon(Icons.map, size: 20),
            label: Text(app.tr('Open in Google Maps', 'Google Maps-ல் திற'), style: ts(15, weight: FontWeight.w700)),
          ),
        ),
      ],
    );
  }
}
