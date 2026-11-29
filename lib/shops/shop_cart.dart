import 'package:flutter/foundation.dart';

import 'shop_models.dart';
import 'shop_repo.dart';

/// The shop bag. Items of many shops can be in it; the server makes one order per shop.
class ShopCart extends ChangeNotifier {
  final List<ShopLine> lines = <ShopLine>[];
  String fulfil = 'Delivery'; // Delivery / Pickup
  String note = '';

  bool get isEmpty => lines.isEmpty;
  int get count => lines.fold<int>(0, (s, l) => s + l.qty);
  double get itemsTotal => lines.fold<double>(0, (s, l) => s + l.price * l.qty);

  int get maxQty => (int.tryParse(shopRepo.cfg('Shop.MaxItemQty', '20')) ?? 20).clamp(1, 99).toInt();

  /// The shops that have something in the bag (in the order they were added).
  List<Shop> get shops {
    final out = <Shop>[];
    for (final l in lines) {
      if (!out.any((s) => s.id == l.shop.id)) out.add(l.shop);
    }
    return out;
  }

  List<ShopLine> linesOf(int shopId) => [for (final l in lines) if (l.shop.id == shopId) l];
  int countOf(int shopId) => linesOf(shopId).fold<int>(0, (s, l) => s + l.qty);
  double totalOf(int shopId) => linesOf(shopId).fold<double>(0, (s, l) => s + l.price * l.qty);
  int qtyOfItem(int itemId) => lines.where((l) => l.itemId == itemId).fold<int>(0, (s, l) => s + l.qty);

  void setFulfil(String f) {
    if (fulfil == f) return;
    fulfil = f;
    notifyListeners();
  }

  void add(Shop shop, ShopItem item, {ShopVariant? variant, String pack = '', String note = '', int qty = 1}) {
    for (final l in lines) {
      if (l.shop.id == shop.id && l.same(item.id, variant?.id, pack, note.trim())) {
        l.qty = (l.qty + qty).clamp(1, maxQty).toInt();
        notifyListeners();
        return;
      }
    }
    lines.add(ShopLine(
      shop: shop,
      itemId: item.id,
      variantId: variant?.id,
      name: item.name,
      variantLabel: variant?.label,
      pack: pack,
      note: note.trim(),
      price: item.price + (variant?.delta ?? 0),
      image: item.image,
      qty: qty.clamp(1, maxQty).toInt(),
    ));
    notifyListeners();
  }

  void inc(ShopLine l) {
    if (l.qty < maxQty) l.qty++;
    notifyListeners();
  }

  void dec(ShopLine l) {
    l.qty--;
    if (l.qty <= 0) lines.remove(l);
    notifyListeners();
  }

  /// "-" on a catalog row: takes one off the item (the last option added when it has several).
  void decItem(int itemId) {
    for (var i = lines.length - 1; i >= 0; i--) {
      if (lines[i].itemId == itemId) {
        dec(lines[i]);
        return;
      }
    }
  }

  void clear() {
    lines.clear();
    note = '';
    notifyListeners();
  }

  /// The bag as the server wants it (no prices - the server calculates everything).
  List<Map<String, dynamic>> itemsJson() => [
        for (final l in lines)
          <String, dynamic>{
            'itemId': l.itemId,
            if (l.variantId != null) 'variantId': l.variantId,
            'qty': l.qty,
            if (l.pack.isNotEmpty) 'pack': l.pack,
            if (l.note.isNotEmpty) 'note': l.note,
          },
      ];
}

final ShopCart shopCart = ShopCart();
