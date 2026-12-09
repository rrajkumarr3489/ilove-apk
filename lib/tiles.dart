import 'package:flutter/material.dart';

import 'bus/bus_repo.dart';
import 'theme.dart';
import 'feature_flags.dart';

/// A tile on the home screen. Only tiles with [live] = true open a working module.
class TileInfo {
  final String key;
  final String title;
  final String titleTa;
  final IconData icon;
  final Color color;
  final bool live;
  final String tagline;
  final String taglineTa;

  const TileInfo({
    required this.key,
    required this.title,
    required this.titleTa,
    required this.icon,
    required this.color,
    this.live = false,
    this.tagline = '',
    this.taglineTa = '',
  });
}

const List<TileInfo> kTiles = [
  TileInfo(
      key: 'bus',
      title: 'Bus Timings',
      titleTa: 'பேருந்து நேரங்கள்',
      icon: Icons.directions_bus_rounded,
      color: kTileBus,
      live: true),
  TileInfo(
      key: 'news',
      title: 'News',
      titleTa: 'செய்திகள்',
      icon: Icons.newspaper_rounded,
      color: kTileNews,
      live: true),
  TileInfo(
      key: 'train',
      title: 'Train Timings',
      titleTa: 'ரயில் நேரங்கள்',
      icon: Icons.train_rounded,
      color: kTileTrain),
  TileInfo(
      key: 'services',
      title: 'Home Services',
      titleTa: 'உதவி சேவைகள்',
      icon: Icons.build_rounded,
      color: kTileServices,
      live: true),
  TileInfo(
      key: 'parcel',
      title: 'Local Rides',
      titleTa: 'உள்ளூர் வாகனங்கள்',
      icon: Icons.electric_rickshaw_rounded,
      color: kTileParcel,
      live: true,
      tagline: 'Auto, load auto & tri-cycle',
      taglineTa: 'ஆட்டோ, லோடு ஆட்டோ & முச்சக்கர வண்டி'),
  TileInfo(
      key: 'shops',
      title: 'Shops',
      titleTa: 'கடைகள்',
      icon: Icons.storefront_rounded,
      color: kTileShops,
      live: true),
  TileInfo(
      key: 'food',
      title: 'Food & Hotels',
      titleTa: 'உணவகங்கள்',
      icon: Icons.restaurant_rounded,
      color: kTileFood,
      live: true),
  TileInfo(
      key: 'classifieds',
      title: 'Jobs',
      titleTa: 'வேலை வாய்ப்புகள்',
      icon: Icons.work_outline_rounded,
      color: kTileJobs,
      live: true,
      tagline: 'Jobs near Aruppukottai',
      taglineTa: 'அருப்புக்கோட்டை அருகில் வேலைகள்'),
  TileInfo(
      key: 'report',
      title: 'Report a Problem',
      titleTa: 'பிரச்சனை தெரிவிக்க',
      icon: Icons.campaign_rounded,
      color: kTileReport,
      live: true,
      tagline: 'Tell us about any problem',
      taglineTa: 'எந்த சிக்கலையும் தெரிவியுங்கள்'),
  TileInfo(
      key: 'ai',
      title: 'AI Assistant',
      titleTa: 'AI உதவியாளர்',
      icon: Icons.smart_toy_rounded,
      color: kTileAi),
];

IconData _iconFor(String name) {
  switch (name) {
    case 'article':
      return Icons.newspaper_rounded;
    case 'directions_bus':
      return Icons.directions_bus_rounded;
    case 'train':
      return Icons.train_rounded;
    case 'build':
      return Icons.build_rounded;
    case 'local_shipping':
      return Icons.local_shipping_rounded;
    case 'store':
      return Icons.storefront_rounded;
    case 'restaurant':
      return Icons.restaurant_rounded;
    case 'temple_hindu':
      return Icons.temple_hindu_rounded;
    case 'work':
      return Icons.work_outline_rounded;
    case 'report_problem':
      return Icons.campaign_rounded;
    case 'smart_toy':
      return Icons.smart_toy_rounded;
    default:
      return Icons.apps_rounded;
  }
}

Color _colorFor(String hex, Color fallback) {
  if (hex.length != 7 || !hex.startsWith('#')) return fallback;
  final v = int.tryParse(hex.substring(1), radix: 16);
  return v == null ? fallback : Color(0xFF000000 | v);
}

/// The home-screen sections. They come from the server (names, taglines, colours, which are live),
/// so they can be changed without a new APK. If the server list has not been downloaded yet, the built-in list is used.
List<TileInfo> currentTiles() {
  final all = _allTiles();
  final noRides = (repo.settings['Rides.Enabled'] ?? '1') == '0';
  final noTrain = (repo.settings['Trains.Enabled'] ?? '1') == '0';
  // Food & Hotels and Shops are "Coming soon" until the server switch (App.ShowFood / App.ShowShops = '1') turns them on.
  // AI Assistant is live (switch: Assistant.Enabled = '0' puts it back to "Coming soon"). Train Timings is live (switch: Trains.Enabled = '0' hides it again).
  return all.where((t) => !noRides || t.key != 'parcel').map((t) {
    bool live = t.live;
    if (t.key == 'food') live = showFood;
    if (t.key == 'shops') live = showShops;
    if (t.key == 'ai') live = (repo.settings['Assistant.Enabled'] ?? '1') != '0';
    if (t.key == 'train') live = !noTrain;
    if (live == t.live) return t;
    return TileInfo(key: t.key, title: t.title, titleTa: t.titleTa, icon: t.icon, color: t.color, live: live, tagline: t.tagline, taglineTa: t.taglineTa);
  }).toList();
}

/// The home screen hides Food & Hotels and Shops completely until they are switched on (they still show as "Coming soon" in All services).
bool showOnHome(TileInfo t) => (t.key != 'food' || showFood) && (t.key != 'shops' || showShops);

List<TileInfo> _allTiles() {
  if (repo.sections.isEmpty) return kTiles;
  final list = <TileInfo>[];
  final rows = List<Map<String, dynamic>>.of(repo.sections);
  rows.sort((a, b) => ((a['sortOrder'] as num?) ?? 0).compareTo((b['sortOrder'] as num?) ?? 0));
  for (final r in rows) {
    final key = (r['sectionKey'] ?? '').toString();
    final fallback = kTiles.where((t) => t.key == key).toList();
    final base = fallback.isEmpty ? null : fallback.first;
    // "parcel" is now Local Rides (the name, icon and line are fixed in the app)
    final rides = key == 'parcel' && base != null;
    list.add(TileInfo(
      key: key,
      title: rides ? base!.title : (r['nameEn'] ?? '').toString(),
      titleTa: rides ? base!.titleTa : (r['nameTa'] ?? '').toString(),
      icon: rides ? base!.icon : _iconFor((r['iconName'] ?? '').toString()),
      // colours are fixed in the app (see kTile* in theme.dart): the server colour is not used
      color: base?.color ?? kTileBus,
      live: (r['isLive'] == true && key == 'bus') || key == 'news' || key == 'classifieds' || key == 'report' || key == 'food' || key == 'shops' || key == 'services' || key == 'parcel' || key == 'train' || key == 'ai',
      tagline: rides ? base!.tagline : (r['taglineEn'] ?? '').toString(),
      taglineTa: rides ? base!.taglineTa : (r['taglineTa'] ?? '').toString(),
    ));
  }
  return list;
}
