import '../app_state.dart';

double _d(dynamic v) => v is num ? v.toDouble() : (double.tryParse('${v ?? ''}') ?? 0);
bool _b(dynamic v) => v == true || v == 1;
int _i(dynamic v) => v is num ? v.toInt() : (int.tryParse('${v ?? ''}') ?? 0);
String? _s(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

String _pick(String en, String? ta) => (app.lang == 'ta' && ta != null && ta.isNotEmpty) ? ta : en;

/// "350 m" / "1.2 km" from a distance in km (null when the location is not known).
String? kmText(double? km) {
  if (km == null) return null;
  if (km < 1) return '${(km * 1000).round()} m';
  return '${km.toStringAsFixed(1)} km';
}

class ShopCategory {
  final int id;
  final String nameEn;
  final String? nameTa;
  final String? image;
  ShopCategory({required this.id, required this.nameEn, this.nameTa, this.image});
  String get name => _pick(nameEn, nameTa);
  factory ShopCategory.fromJson(Map<String, dynamic> j) => ShopCategory(id: _i(j['shopCategoryId']), nameEn: _s(j['nameEn']) ?? '', nameTa: _s(j['nameTa']), image: _s(j['imageFile']));
}

class Shop {
  final int id;
  final String nameEn;
  final String? nameTa;
  final String? shortName;
  final String? area;
  final String? categoryLabel;
  final String? cover;
  final String? phone;
  final String? branchAddress;
  final String? offer;
  final bool openNow;
  final bool acceptsOrders;
  final bool acceptsSlip;
  final bool acceptsCatalog;
  final bool cod;
  final bool canDeliver;
  final bool canPickup;
  final int etaMin;
  final int pickupEtaMin;
  final double? rating;
  final int ratingCount;
  final double minOrder;
  final double? distanceKm;
  final bool within1Km;
  final bool inRange;
  final List<int> categoryIds;
  final double? lat;
  final double? lon;
  final double? deliveryFee;
  final double? packingFee;

  Shop({
    required this.id,
    required this.nameEn,
    this.nameTa,
    this.shortName,
    this.area,
    this.categoryLabel,
    this.cover,
    this.phone,
    this.branchAddress,
    this.offer,
    this.openNow = true,
    this.acceptsOrders = true,
    this.acceptsSlip = true,
    this.acceptsCatalog = true,
    this.cod = true,
    this.canDeliver = true,
    this.canPickup = true,
    this.etaMin = 20,
    this.pickupEtaMin = 10,
    this.rating,
    this.ratingCount = 0,
    this.minOrder = 0,
    this.distanceKm,
    this.within1Km = false,
    this.inRange = true,
    this.categoryIds = const <int>[],
    this.lat,
    this.lon,
    this.deliveryFee,
    this.packingFee,
  });

  String get name => _pick(nameEn, nameTa);
  String get short => (shortName != null && shortName!.isNotEmpty) ? shortName! : name;
  String? get distance => kmText(distanceKm);
  bool get canOrder => openNow && acceptsOrders;

  /// "2.4k+" style rating count.
  String get ratingText {
    if (ratingCount >= 1000) return '${(ratingCount / 1000).toStringAsFixed(1)}k+';
    return '$ratingCount';
  }

  factory Shop.fromJson(Map<String, dynamic> j) {
    final ids = <int>[];
    for (final p in '${j['categoryIds'] ?? ''}'.split(',')) {
      final v = int.tryParse(p.trim());
      if (v != null) ids.add(v);
    }
    final km = j['distanceKm'];
    return Shop(
      id: _i(j['shopId']),
      nameEn: _s(j['nameEn']) ?? '',
      nameTa: _s(j['nameTa']),
      shortName: _s(j['shortName']),
      area: _s(j['area']),
      categoryLabel: _s(j['categoryLabel']),
      cover: _s(j['coverFile']),
      phone: _s(j['phone']),
      branchAddress: _s(j['branchAddress']),
      offer: _s(j['offerText']),
      openNow: j['isOpenNow'] == null ? true : _b(j['isOpenNow']),
      acceptsOrders: j['acceptsOrders'] == null ? true : _b(j['acceptsOrders']),
      acceptsSlip: j['acceptsSlip'] == null ? true : _b(j['acceptsSlip']),
      acceptsCatalog: j['acceptsCatalog'] == null ? true : _b(j['acceptsCatalog']),
      cod: j['codEnabled'] == null ? true : _b(j['codEnabled']),
      canDeliver: j['deliveryEnabled'] == null ? true : _b(j['deliveryEnabled']),
      canPickup: j['pickupEnabled'] == null ? true : _b(j['pickupEnabled']),
      etaMin: j['deliveryEtaMin'] == null ? 20 : _i(j['deliveryEtaMin']),
      pickupEtaMin: j['pickupEtaMin'] == null ? 10 : _i(j['pickupEtaMin']),
      rating: j['ratingAvg'] == null ? null : _d(j['ratingAvg']),
      ratingCount: _i(j['ratingCount']),
      minOrder: _d(j['minOrder']),
      distanceKm: km == null ? null : _d(km),
      within1Km: _b(j['within1Km']),
      inRange: j['inDeliveryRange'] == null ? true : _b(j['inDeliveryRange']),
      categoryIds: ids,
      lat: j['latitude'] == null ? null : _d(j['latitude']),
      lon: j['longitude'] == null ? null : _d(j['longitude']),
      deliveryFee: j['deliveryFeeShown'] == null ? null : _d(j['deliveryFeeShown']),
      packingFee: j['packingFeeShown'] == null ? null : _d(j['packingFeeShown']),
    );
  }
}

class ShopVariant {
  final int id;
  final String labelEn;
  final String? labelTa;
  final double delta;
  ShopVariant({required this.id, required this.labelEn, this.labelTa, required this.delta});
  String get label => _pick(labelEn, labelTa);
  factory ShopVariant.fromJson(Map<String, dynamic> j) => ShopVariant(id: _i(j['variantId']), labelEn: _s(j['labelEn']) ?? '', labelTa: _s(j['labelTa']), delta: _d(j['priceDelta']));
}

class ShopItem {
  final int id;
  final int shopId;
  final String section;
  final String nameEn;
  final String? nameTa;
  final String? descEn;
  final String? descTa;
  final double price;
  final double? oldPrice;
  final String? image;
  final double? rating;
  final bool bestseller;
  final bool localRate;
  final bool inStock;
  final bool hasVariants;
  List<ShopVariant> variants;

  ShopItem({
    required this.id,
    required this.shopId,
    required this.section,
    required this.nameEn,
    this.nameTa,
    this.descEn,
    this.descTa,
    required this.price,
    this.oldPrice,
    this.image,
    this.rating,
    this.bestseller = false,
    this.localRate = false,
    this.inStock = true,
    this.hasVariants = false,
    List<ShopVariant>? variants,
  }) : variants = variants ?? <ShopVariant>[];

  String get name => _pick(nameEn, nameTa);
  String get desc => _pick(descEn ?? '', descTa);

  factory ShopItem.fromJson(Map<String, dynamic> j) => ShopItem(
        id: _i(j['itemId']),
        shopId: _i(j['shopId']),
        section: _s(j['section']) ?? 'Items',
        nameEn: _s(j['nameEn']) ?? '',
        nameTa: _s(j['nameTa']),
        descEn: _s(j['descEn']),
        descTa: _s(j['descTa']),
        price: _d(j['price']),
        oldPrice: j['oldPrice'] == null ? null : _d(j['oldPrice']),
        image: _s(j['imageFile']),
        rating: j['itemRating'] == null ? null : _d(j['itemRating']),
        bestseller: _b(j['isBestseller']),
        localRate: _b(j['isLocalRate']),
        inStock: j['inStock'] == null ? true : _b(j['inStock']),
        hasVariants: _b(j['hasVariants']),
      );
}

class ShopMenu {
  final Shop shop;
  final List<ShopItem> items;
  ShopMenu(this.shop, this.items);

  List<String> get sections {
    final out = <String>[];
    for (final i in items) {
      if (!out.contains(i.section)) out.add(i.section);
    }
    return out;
  }

  factory ShopMenu.fromJson(Map<String, dynamic> j) {
    final shop = Shop.fromJson(Map<String, dynamic>.from(j['shop'] as Map));
    final items = <ShopItem>[for (final x in (j['items'] as List<dynamic>? ?? const <dynamic>[])) ShopItem.fromJson(Map<String, dynamic>.from(x as Map))];
    final byId = <int, ShopItem>{for (final i in items) i.id: i};
    for (final v in (j['variants'] as List<dynamic>? ?? const <dynamic>[])) {
      final m = Map<String, dynamic>.from(v as Map);
      byId[_i(m['itemId'])]?.variants.add(ShopVariant.fromJson(m));
    }
    return ShopMenu(shop, items);
  }
}

/// One line of the bag (an item with its pack size, packing choice and note).
class ShopLine {
  final Shop shop;
  final int itemId;
  final int? variantId;
  final String name;
  final String? variantLabel;
  final String pack;
  final String note;
  final double price;
  final String? image;
  int qty;

  ShopLine({
    required this.shop,
    required this.itemId,
    this.variantId,
    required this.name,
    this.variantLabel,
    required this.pack,
    required this.note,
    required this.price,
    this.image,
    this.qty = 1,
  });

  bool same(int item, int? variant, String p, String n) => itemId == item && variantId == variant && pack == p && note == n;

  String get summary {
    final parts = <String>[];
    if (variantLabel != null && variantLabel!.isNotEmpty) parts.add(variantLabel!);
    if (pack.isNotEmpty) parts.add(pack);
    if (note.isNotEmpty) parts.add('"$note"');
    return parts.join(' • ');
  }
}
