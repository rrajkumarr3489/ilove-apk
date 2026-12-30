import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../app_state.dart';
import '../new_header.dart';
import '../theme.dart';
import 'bus_models.dart';
import 'bus_repo.dart';
import 'bus_widgets.dart';
import 'maps_util.dart';

/// Pick a place from the list or from the map. Returns the chosen [Place].
class PlacePickerScreen extends StatefulWidget {
  final String title;

  /// false = only places that already have buses (search screens); true = every place (adding a new bus).
  final bool allPlaces;

  const PlacePickerScreen({super.key, required this.title, this.allPlaces = false});

  @override
  State<PlacePickerScreen> createState() => _PlacePickerScreenState();
}

class _PlacePickerScreenState extends State<PlacePickerScreen> {
  final TextEditingController _q = TextEditingController();
  bool _map = false;
  Place? _sel;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  String _subtitle(Place p) {
    final parent = p.parentId == null ? null : repo.places[p.parentId!];
    final t = placeTypeLabel(p.type);
    return parent == null ? t : '$t · ${parent.name(app.lang)}';
  }

  Widget _empty() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 40, 20, 10),
      child: Column(
        children: [
          Container(
            width: 74,
            height: 74,
            decoration: BoxDecoration(color: kNxSoft, shape: BoxShape.circle, border: Border.all(color: kNxBorder)),
            child: const Icon(Icons.search_off_rounded, color: kNxNavy, size: 34),
          ),
          const SizedBox(height: 16),
          Text(app.tr('No place found', 'இடம் எதுவும் கிடைக்கவில்லை'), textAlign: TextAlign.center, style: ts(18, weight: FontWeight.w800, color: kNxInk)),
          const SizedBox(height: 6),
          Text(app.tr('Try a different spelling.', 'வேறு எழுத்துக்கூட்டலில் தேடிப் பாருங்கள்.'), textAlign: TextAlign.center, style: ts(14, color: kNxMuted)),
        ],
      ),
    );
  }

  Widget _row(Place p) {
    final pos = repo.coordOf(p.id);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: kNxBorder, width: 1.4)),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => Navigator.pop(context, p),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(color: kNxSoft, borderRadius: BorderRadius.circular(16)),
                  child: Icon(placeIcon(p.type), color: kNxNavy, size: 25),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name(app.lang), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(17, weight: FontWeight.w800, color: kNxInk)),
                      const SizedBox(height: 2),
                      Text(_subtitle(p), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13.5, color: kNxMuted)),
                    ],
                  ),
                ),
                if (pos != null)
                  IconButton(
                    tooltip: 'Google Maps',
                    icon: const Icon(Icons.map_outlined, color: kNxGold, size: 26),
                    onPressed: () => openInGoogleMaps(context, pos),
                  )
                else
                  const Padding(padding: EdgeInsets.only(right: 8), child: Icon(Icons.chevron_right_rounded, color: kNxGold, size: 28)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _mapView(List<Place> places) {
    final withPos = places.where((p) => p.lat != null && p.lng != null).toList();
    final markers = <Marker>[
      for (final p in withPos)
        Marker(
          point: LatLng(p.lat!, p.lng!),
          width: 44,
          height: 44,
          child: GestureDetector(
            onTap: () => setState(() => _sel = p),
            child: Icon(Icons.location_on, size: 40, color: identical(_sel, p) ? kNxGold : kNxNavy),
          ),
        ),
    ];
    final sel = _sel;
    return Stack(
      children: [
        FlutterMap(
          options: MapOptions(
            initialCenter: kHomePoint,
            initialZoom: 9,
            onTap: (tapPos, point) => setState(() => _sel = null),
          ),
          children: [
            TileLayer(urlTemplate: kTileUrl, userAgentPackageName: kTileAgent),
            MarkerLayer(markers: markers),
          ],
        ),
        Positioned(
          left: 6,
          bottom: sel == null ? 4 : 150,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            color: Colors.white70,
            child: Text('© OpenStreetMap contributors', style: ts(10, color: kNxMuted)),
          ),
        ),
        if (sel != null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: kNxBorder, width: 1.4),
                boxShadow: const [BoxShadow(color: Color(0x261D5282), blurRadius: 14, offset: Offset(0, 4))],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(sel.name(app.lang), style: ts(19, weight: FontWeight.w800, color: kNxInk)),
                  Text(_subtitle(sel), style: ts(14, color: kNxMuted)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => Navigator.pop(context, sel),
                          child: Container(
                            height: 50,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              gradient: const LinearGradient(colors: [Color(0xFF2B7BAE), Color(0xFF1B4F80)]),
                              boxShadow: const [BoxShadow(color: Color(0x401D5282), blurRadius: 10, offset: Offset(0, 4))],
                            ),
                            child: Text(app.tr('Select', 'தேர்வு செய்'), style: ts(16.5, weight: FontWeight.w800, color: Colors.white)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: () => openInGoogleMaps(context, LatLng(sel.lat!, sel.lng!)),
                        child: Container(
                          height: 50,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: kNxBorder, width: 1.6)),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.map_outlined, size: 20, color: kNxNavy),
                            const SizedBox(width: 6),
                            Text('Google Maps', style: ts(14.5, weight: FontWeight.w700, color: kNxNavy)),
                          ]),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _search() {
    return Container(
      height: 56,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: kNxBorder, width: 1.4)),
      child: Row(
        children: [
          const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Icon(Icons.search_rounded, color: kNxInk, size: 26)),
          Expanded(
            child: TextField(
              controller: _q,
              autofocus: !_map,
              onChanged: (_) => setState(() {}),
              style: ts(16, color: kNxInk),
              decoration: InputDecoration(
                hintText: app.tr('Search place', 'இடத்தைத் தேடுங்கள்'),
                hintStyle: ts(15.5, color: kNxMuted),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          if (_q.text.isNotEmpty)
            IconButton(icon: const Icon(Icons.close_rounded, size: 21, color: kNxMuted), onPressed: () => setState(() => _q.clear())),
        ],
      ),
    );
  }

  Widget _modeBtn(IconData icon, bool on, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: on ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          boxShadow: on ? const [BoxShadow(color: Color(0x1A000000), blurRadius: 4, offset: Offset(0, 1))] : null,
        ),
        child: Icon(icon, size: 22, color: on ? kNxNavy : kNxMuted),
      ),
    );
  }

  Widget _toggle() {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: kNxSoft, borderRadius: BorderRadius.circular(20), border: Border.all(color: kNxBorder)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _modeBtn(Icons.list_rounded, !_map, () => setState(() {
                _map = false;
                _sel = null;
              })),
          _modeBtn(Icons.map_rounded, _map, () => setState(() {
                _map = true;
                _sel = null;
              })),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: busListen,
      builder: (context, _) {
        final places = repo.servedPlaces(_q.text, all: widget.allPlaces);
        return Scaffold(
          backgroundColor: kNxBg,
          body: Column(
            children: [
              NxTopBar(trailing: _toggle()),
              if (_map) ...[
                Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 10), child: _search()),
                Expanded(child: _mapView(places)),
              ] else
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 24),
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    children: [
                      NxHero(
                        eyebrow: app.tr('LOCAL TRAVEL', 'உள்ளூர் பயணம்'),
                        title: widget.title,
                        subtitle: app.tr('Pick from the list or the map', 'பட்டியல் அல்லது வரைபடத்தில் தேர்வு செய்'),
                        place: app.tr('Aruppukottai', 'அருப்புக்கோட்டை'),
                        asset: 'bus',
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _search(),
                            const SizedBox(height: 14),
                            if (places.isEmpty) _empty() else for (final p in places) _row(p),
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
