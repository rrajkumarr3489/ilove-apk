import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../app_state.dart';
import '../bus/bus_api.dart';
import 'shop_models.dart';

/// Shops, categories and catalogs read from the server. Keeps what it read on the phone so the screen opens at once next time.
class ShopRepo extends ChangeNotifier {
  List<ShopCategory> categories = <ShopCategory>[];
  List<Shop> shops = <Shop>[];
  Map<String, String> config = <String, String>{};
  bool loading = false;
  bool loadedOnce = false;
  String? error;
  final Map<int, ShopMenu> _menus = <int, ShopMenu>{};

  String cfg(String key, [String def = '']) => config[key] ?? def;
  bool flag(String key, [bool def = true]) {
    final v = config[key];
    if (v == null) return def;
    final t = v.trim().toLowerCase();
    return t == '1' || t == 'true' || t == 'yes';
  }

  double number(String key, double def) => double.tryParse(cfg(key, '')) ?? def;

  /// Comma separated setting -> list ("Eco Cloth Bag,Sealed Box Pack").
  List<String> list(String key, String def) => [for (final p in cfg(key, def).split(',')) if (p.trim().isNotEmpty) p.trim()];

  bool get hasDistance => shops.any((s) => s.distanceKm != null);

  void _apply(Map<String, dynamic> j) {
    categories = [for (final x in (j['categories'] as List<dynamic>? ?? const <dynamic>[])) ShopCategory.fromJson(Map<String, dynamic>.from(x as Map))];
    shops = [for (final x in (j['shops'] as List<dynamic>? ?? const <dynamic>[])) Shop.fromJson(Map<String, dynamic>.from(x as Map))];
  }

  void restore() {
    final h = app.getString('shops.home');
    if (shops.isEmpty && h != null && h.isNotEmpty) {
      try {
        _apply(jsonDecode(h) as Map<String, dynamic>);
        loadedOnce = shops.isNotEmpty;
      } catch (_) {}
    }
    final c = app.getString('shops.config');
    if (config.isEmpty && c != null && c.isNotEmpty) {
      try {
        config = (jsonDecode(c) as Map<String, dynamic>).map((k, v) => MapEntry(k, '$v'));
      } catch (_) {}
    }
  }

  Future<void> load({bool force = false}) async {
    if (loading) return;
    if (loadedOnce && !force) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final j = await BusApi.get('/shops/home') as Map<String, dynamic>;
      _apply(j);
      await app.setString('shops.home', jsonEncode(j));
      loadedOnce = true;
    } catch (e) {
      if (shops.isEmpty) error = BusApi.friendly(e);
    }
    loading = false;
    notifyListeners();
    loadConfig();
  }

  Future<void> loadConfig() async {
    try {
      final j = await BusApi.get('/shops/config') as Map<String, dynamic>;
      final m = (j['settings'] as Map<String, dynamic>? ?? const <String, dynamic>{});
      config = m.map((k, v) => MapEntry(k, '$v'));
      await app.setString('shops.config', jsonEncode(config));
      notifyListeners();
    } catch (_) {}
  }

  ShopMenu? cachedMenu(int id) => _menus[id];

  /// Always asks the server (prices and "out of stock" change) and keeps the answer.
  Future<ShopMenu> loadMenu(int id) async {
    final j = await BusApi.get('/shops/$id/menu') as Map<String, dynamic>;
    final m = ShopMenu.fromJson(j);
    _menus[id] = m;
    return m;
  }

  Shop? byId(int id) {
    for (final s in shops) {
      if (s.id == id) return s;
    }
    return _menus[id]?.shop;
  }
}

final ShopRepo shopRepo = ShopRepo();
