import 'package:flutter/material.dart';

import '../app_state.dart';
import '../new_header.dart';
import '../theme.dart';
import 'bus_models.dart';
import 'bus_repo.dart';
import 'bus_widgets.dart';
import 'route_detail_screen.dart';

/// Cancelled / delayed / diverted buses and other bus notices for today.
class NoticesScreen extends StatelessWidget {
  const NoticesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: busListen,
      builder: (context, _) {
        final list = repo.activeNotices(DateTime.now());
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
                      title: app.tr('Bus notices', 'பேருந்து அறிவிப்புகள்'),
                      subtitle: app.tr('Cancelled, delayed and diverted buses', 'ரத்து, தாமதம், பாதை மாற்றம்'),
                      place: app.tr('Aruppukottai', 'அருப்புக்கோட்டை'),
                      asset: 'bus',
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: list.isEmpty ? const _NoNotices() : _items(context, list),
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

  Widget _items(BuildContext context, List<Notice> list) {
    return Column(children: [for (final n in list) _tile(context, n)]);
  }

  Widget _tile(BuildContext context, Notice n) => NoticeList._tileFor(context, n);
}

class _NoNotices extends StatelessWidget {
  const _NoNotices();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 30, 10, 10),
      child: Column(
        children: [
          Container(
            width: 74,
            height: 74,
            decoration: BoxDecoration(color: kNxSoft, shape: BoxShape.circle, border: Border.all(color: kNxBorder)),
            child: const Icon(Icons.verified_outlined, color: kNxNavy, size: 34),
          ),
          const SizedBox(height: 16),
          Text(app.tr('No notices', 'அறிவிப்புகள் இல்லை'), textAlign: TextAlign.center, style: ts(18, weight: FontWeight.w800, color: kNxInk)),
          const SizedBox(height: 6),
          Text(app.tr('All buses are running as per the timetable.', 'எல்லா பேருந்துகளும் அட்டவணைப்படி இயங்குகின்றன.'),
              textAlign: TextAlign.center, style: ts(14, color: kNxMuted, height: 1.4)),
        ],
      ),
    );
  }
}

/// The notice list itself (also used inside the Updates tab).
class NoticeList extends StatelessWidget {
  const NoticeList({super.key});

  static Widget _tileFor(BuildContext context, Notice n) {
    return NoticeTile(
      n,
      routeLabel: _label(n.routeId, n.tripId),
      onTap: () {
        final id = n.routeId ?? _routeOfTrip(n.tripId);
        if (id == null || repo.routes[id] == null) return;
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => RouteDetailScreen(routeId: id, tripId: n.tripId, date: DateTime.now())),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = repo.activeNotices(DateTime.now());
    if (list.isEmpty) return const Center(child: _NoNotices());
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [for (final n in list) _tileFor(context, n)],
    );
  }

  static int? _routeOfTrip(int? tripId) {
    if (tripId == null) return null;
    for (final e in repo.tripsByRoute.entries) {
      for (final t in e.value) {
        if (t.id == tripId) return e.key;
      }
    }
    return null;
  }

  static String _label(int? routeId, int? tripId) {
    final id = routeId ?? _routeOfTrip(tripId);
    final r = id == null ? null : repo.routes[id];
    return r == null ? '' : routeTitle(r);
  }
}
