import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../bus/bus_api.dart';
import '../food/food_models.dart' show rupee;
import '../food/food_widgets.dart' show NetImg;
import '../theme.dart';
import 'shop_cart.dart';
import 'shop_models.dart';
import 'shop_repo.dart';
import 'shop_slip.dart';
import 'shop_widgets.dart';

/// One shop: "Upload Slip / Photo" tab and "Choose 1-by-1" catalog tab.
class ShopStoreScreen extends StatefulWidget {
  final int shopId;
  final String tab; // slip / catalog
  const ShopStoreScreen({super.key, required this.shopId, this.tab = 'slip'});

  @override
  State<ShopStoreScreen> createState() => _ShopStoreScreenState();
}

class _ShopStoreScreenState extends State<ShopStoreScreen> {
  ShopMenu? _menu;
  String? _err;
  late String _tab;
  String _section = 'All';
  final TextEditingController _q = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tab = widget.tab;
    _menu = shopRepo.cachedMenu(widget.shopId);
    _load();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final m = await shopRepo.loadMenu(widget.shopId);
      if (mounted) {
        setState(() {
          _menu = m;
          _err = null;
          if (!m.shop.acceptsSlip && _tab == 'slip') _tab = 'catalog';
          if (!m.shop.acceptsCatalog && _tab == 'catalog' && m.shop.acceptsSlip) _tab = 'slip';
        });
      }
    } catch (e) {
      if (mounted && _menu == null) setState(() => _err = BusApi.friendly(e));
    }
  }

  void _switchTo(Shop s) {
    if (s.id == widget.shopId) return;
    Navigator.pushReplacement(context, MaterialPageRoute<void>(settings: const RouteSettings(name: 'shop_store'), builder: (_) => ShopStoreScreen(shopId: s.id, tab: _tab)));
  }

  @override
  Widget build(BuildContext context) {
    final fallback = shopRepo.byId(widget.shopId);
    final shop = _menu?.shop ?? fallback;
    return ListenableBuilder(
      listenable: Listenable.merge([shopRepo, shopCart, app]),
      builder: (c, _) => shopScale(
        c,
        Scaffold(
          backgroundColor: kTint.withOpacity(0.45),
          bottomNavigationBar: const ShopBottom(tab: 0),
          body: SafeArea(
            bottom: false,
            child: shop == null
                ? Center(child: _err == null ? const CircularProgressIndicator() : Padding(padding: const EdgeInsets.all(24), child: Text(_err!, textAlign: TextAlign.center, style: ts(13, color: kMuted))))
                : ListView(padding: EdgeInsets.zero, children: [
                    _top(c, shop),
                    _hero(c, shop),
                    _tabs(shop),
                    if (_tab == 'slip') Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 24), child: _slipTab(shop)) else _catalogTab(c, shop),
                    const SizedBox(height: 20),
                  ]),
          ),
        ),
      ),
    );
  }

  Widget _top(BuildContext context, Shop shop) {
    final shops = shopRepo.shops;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      color: Colors.white,
      child: Column(children: [
        Row(children: [
          GestureDetector(onTap: () => Navigator.pop(context), child: Container(width: 38, height: 38, decoration: BoxDecoration(color: kTint, shape: BoxShape.circle), child: const Icon(Icons.arrow_back_rounded, size: 18, color: kBrand))),
          const SizedBox(width: 10),
          const Expanded(child: FulfilSwitch(compact: true)),
        ]),
        if (shops.length > 1) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 34,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final s in shops)
                GestureDetector(
                  onTap: () => _switchTo(s),
                  child: Container(
                    margin: const EdgeInsets.only(right: 7),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: s.id == shop.id ? kBrand : Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: s.id == shop.id ? kBrand : kBrandMid.withOpacity(0.7))),
                    child: Row(children: [
                      Text(s.short, style: ts(11.5, weight: FontWeight.w800, color: s.id == shop.id ? Colors.white : kInk)),
                      if (shopCart.countOf(s.id) > 0) ...[
                        const SizedBox(width: 5),
                        Container(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1), decoration: BoxDecoration(color: s.id == shop.id ? Colors.white : kBrand, borderRadius: BorderRadius.circular(10)), child: Text('${shopCart.countOf(s.id)}', style: ts(9.5, weight: FontWeight.w800, color: s.id == shop.id ? kBrand : Colors.white))),
                      ],
                    ]),
                  ),
                ),
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _hero(BuildContext context, Shop s) {
    final pick = shopCart.fulfil == 'Pickup';
    final dist = s.distance;
    return Column(children: [
      SizedBox(
        height: 150,
        width: double.infinity,
        child: Stack(fit: StackFit.expand, children: [
          Container(decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFD8E8FF), Color(0xFF5AA3FF)], begin: Alignment.topLeft, end: Alignment.bottomRight)), child: const Icon(Icons.storefront_rounded, size: 50, color: Colors.white54)),
          if (s.cover != null) NetImg(file: s.cover, cacheWidth: 800),
          Container(decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0x99020617), Colors.transparent], begin: Alignment.bottomCenter, end: Alignment.topCenter))),
        ]),
      ),
      Transform.translate(
        offset: const Offset(0, -26),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: shopBox(
            radius: 22,
            shadow: kSoftShadow,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(s.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(17, weight: FontWeight.w800))),
                if (s.rating != null) Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: kGreen, borderRadius: BorderRadius.circular(10)), child: Text('${s.rating!.toStringAsFixed(1)} ★', style: ts(11.5, weight: FontWeight.w800, color: Colors.white))),
              ]),
              if ((s.categoryLabel ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text(s.categoryLabel!, style: ts(11.5, color: kMuted))),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                chipPill(s.openNow ? app.tr('● Open now', '● திறந்துள்ளது') : app.tr('● Closed', '● மூடப்பட்டது'), bg: s.openNow ? const Color(0xFFE6F4EA) : const Color(0xFFFCE8E6), fg: s.openNow ? kGreen : kRed),
                chipPill(pick ? app.tr('Ready in ${s.pickupEtaMin} mins', '${s.pickupEtaMin} நிமிடத்தில் தயார்') : app.tr('${s.etaMin} mins delivery', '${s.etaMin} நிமிட டெலிவரி')),
                if (dist != null) chipPill('📍 $dist'),
                if (s.cod) chipPill('💵 COD', bg: kTintSoft, fg: kInk),
              ]),
              if ((s.branchAddress ?? '').isNotEmpty || (s.phone ?? '').isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: Text(s.branchAddress ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(11, color: kMuted))),
                  if ((s.phone ?? '').isNotEmpty) GestureDetector(onTap: () => launchUrl(Uri.parse('tel:${s.phone}')), child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: kTint, borderRadius: BorderRadius.circular(12)), child: Row(children: [const Icon(Icons.call_rounded, size: 13, color: kBrand), const SizedBox(width: 4), Text(app.tr('Call', 'அழை'), style: ts(11, weight: FontWeight.w800, color: kBrand))]))),
                ]),
              ],
              if ((s.offer ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('🏷️ ${s.offer}', style: ts(11.5, weight: FontWeight.w700, color: kBrandDark))),
              if (!s.openNow || !s.acceptsOrders) Padding(padding: const EdgeInsets.only(top: 8), child: Text(!s.openNow ? app.tr('This shop is closed now. You can look around but cannot order.', 'இந்த கடை இப்போது மூடப்பட்டுள்ளது. பார்க்கலாம், ஆர்டர் செய்ய முடியாது.') : app.tr('This shop is not taking orders now.', 'இந்த கடை இப்போது ஆர்டர் ஏற்கவில்லை.'), style: ts(11.5, weight: FontWeight.w700, color: kRed))),
            ]),
          ),
        ),
      ),
    ]);
  }

  Widget _tabs(Shop s) {
    Widget t(String id, String label, bool show) {
      if (!show) return const SizedBox.shrink();
      final on = _tab == id;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _tab = id),
          child: Container(padding: const EdgeInsets.symmetric(vertical: 10), alignment: Alignment.center, decoration: BoxDecoration(color: on ? kBrand : Colors.transparent, borderRadius: BorderRadius.circular(14)), child: Text(label, style: ts(12.5, weight: FontWeight.w800, color: on ? Colors.white : kInk))),
        ),
      );
    }

    return Transform.translate(
      offset: const Offset(0, -12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kBrandMid.withOpacity(0.7))),
          child: Row(children: [
            t('slip', '📄 ${app.tr('Upload Slip / Photo', 'லிஸ்ட் / போட்டோ')}', s.acceptsSlip),
            t('catalog', '🛒 ${app.tr('Choose 1-by-1', 'ஒவ்வொன்றாக')}', s.acceptsCatalog),
          ]),
        ),
      ),
    );
  }

  Widget _slipTab(Shop s) {
    if (!s.openNow || !s.acceptsOrders) return shopBox(child: Text(app.tr('Lists cannot be sent now.', 'இப்போது லிஸ்ட் அனுப்ப முடியாது.'), style: ts(12.5, color: kMuted)));
    return SlipComposer(shop: s);
  }

  // ---------- catalog ----------
  Widget _catalogTab(BuildContext context, Shop s) {
    final menu = _menu;
    if (menu == null) return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
    final q = _q.text.trim().toLowerCase();
    final sections = menu.sections;
    bool match(ShopItem i) => q.isEmpty || i.nameEn.toLowerCase().contains(q) || (i.nameTa ?? '').contains(q) || (i.descEn ?? '').toLowerCase().contains(q);
    final best = [for (final i in menu.items) if (i.bestseller && match(i)) i];

    Widget chip(String id, String label) {
      final on = _section == id;
      return GestureDetector(
        onTap: () => setState(() => _section = id),
        child: Container(margin: const EdgeInsets.only(right: 7), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), decoration: BoxDecoration(color: on ? kBrand : Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: on ? kBrand : kBrandMid.withOpacity(0.7))), child: Text(label, style: ts(11.5, weight: on ? FontWeight.w800 : FontWeight.w600, color: on ? Colors.white : kInk))),
      );
    }

    final blocks = <Widget>[];
    if (_section == 'All' || _section == 'Best') {
      if (best.isNotEmpty) blocks.add(_sectionBlock(s, app.tr('⭐ Bestsellers', '⭐ அதிகம் விற்பனை'), best));
    }
    for (final sec in sections) {
      if (_section != 'All' && _section != sec) continue;
      final its = [for (final i in menu.items) if (i.section == sec && match(i)) i];
      if (its.isNotEmpty) blocks.add(_sectionBlock(s, sec, its));
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBrandMid.withOpacity(0.7))),
          child: Row(children: [
            const Icon(Icons.search_rounded, size: 18, color: kBrand),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: _q, onChanged: (_) => setState(() {}), style: ts(13), decoration: InputDecoration(isDense: true, border: InputBorder.none, hintText: app.tr('Search in this shop...', 'இந்த கடையில் தேடு...'), hintStyle: ts(12.5, color: kMuted), contentPadding: const EdgeInsets.symmetric(vertical: 12)))),
          ]),
        ),
        const SizedBox(height: 10),
        SizedBox(height: 34, child: ListView(scrollDirection: Axis.horizontal, children: [chip('All', app.tr('All', 'அனைத்தும்')), for (final sec in sections) chip(sec, sec)])),
        const SizedBox(height: 12),
        if (menu.items.isEmpty)
          shopBox(padding: const EdgeInsets.all(26), child: Center(child: Text(app.tr('This shop has not added items yet. You can send a list instead.', 'இந்த கடை இன்னும் பொருட்களை சேர்க்கவில்லை. லிஸ்ட் அனுப்பலாம்.'), textAlign: TextAlign.center, style: ts(12.5, color: kMuted))))
        else if (blocks.isEmpty)
          shopBox(padding: const EdgeInsets.all(26), child: Center(child: Text(app.tr('No items found', 'பொருட்கள் இல்லை'), style: ts(12.5, color: kMuted))))
        else
          ...blocks,
      ]),
    );
  }

  Widget _sectionBlock(Shop s, String title, List<ShopItem> items) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.only(top: 4, bottom: 8), child: Text('$title (${items.length})', style: ts(14.5, weight: FontWeight.w800))),
      for (final i in items) _itemCard(s, i),
    ]);
  }

  Widget _itemCard(Shop s, ShopItem i) {
    final qty = shopCart.qtyOfItem(i.id);
    final can = s.canOrder && i.inStock;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kLine)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 84,
            height: 84,
            child: Stack(fit: StackFit.expand, children: [
              Container(color: kTint, child: const Icon(Icons.shopping_basket_rounded, color: kBrandMid, size: 28)),
              if (i.image != null) NetImg(file: i.image, cacheWidth: 220),
              if (!i.inStock) Container(color: const Color(0xB3FFFFFF), alignment: Alignment.center, child: Text(app.tr('Out of stock', 'இல்லை'), textAlign: TextAlign.center, style: ts(10, weight: FontWeight.w800, color: kRed))),
            ]),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(i.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(13, weight: FontWeight.w800, color: i.inStock ? kInk : kMuted))),
              if (i.rating != null) Text('${i.rating!.toStringAsFixed(1)} ★', style: ts(10.5, weight: FontWeight.w800, color: kGreen)),
            ]),
            if (i.desc.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(i.desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(10.5, color: kMuted, height: 1.3))),
            if (i.localRate || i.bestseller) Padding(padding: const EdgeInsets.only(top: 4), child: Wrap(spacing: 5, children: [if (i.bestseller) chipPill(app.tr('Bestseller', 'அதிகம் விற்பனை'), bg: const Color(0xFFFEF7E0), fg: const Color(0xFF8A5A00)), if (i.localRate) chipPill(app.tr('Local Rate', 'உள்ளூர் விலை'), bg: const Color(0xFFE6F4EA), fg: kGreen)])),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('${i.hasVariants ? app.tr('From ', 'ஆரம்பம் ') : ''}${rupee(i.price)}', style: ts(14, weight: FontWeight.w800)),
                  if (i.oldPrice != null && i.oldPrice! > i.price) Padding(padding: const EdgeInsets.only(left: 6), child: Text(rupee(i.oldPrice!), style: const TextStyle(fontSize: 11, color: kMuted, decoration: TextDecoration.lineThrough))),
                ]),
              ),
              if (qty == 0)
                GestureDetector(
                  onTap: can ? () => _add(s, i) : null,
                  child: Container(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8), decoration: BoxDecoration(color: can ? kTint : kTintSoft, borderRadius: BorderRadius.circular(12), border: Border.all(color: can ? kBrand : kLine)), child: Text(app.tr('ADD', 'சேர்'), style: ts(12, weight: FontWeight.w800, color: can ? kBrand : kMuted))),
                )
              else
                Container(
                  decoration: BoxDecoration(color: kBrand, borderRadius: BorderRadius.circular(12)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    GestureDetector(onTap: () => shopCart.decItem(i.id), child: const Padding(padding: EdgeInsets.symmetric(horizontal: 10, vertical: 7), child: Icon(Icons.remove_rounded, size: 16, color: Colors.white))),
                    Text('$qty', style: ts(13, weight: FontWeight.w800, color: Colors.white)),
                    GestureDetector(
                      onTap: can
                          ? () {
                              final last = shopCart.lines.lastWhere((l) => l.itemId == i.id);
                              shopCart.inc(last);
                            }
                          : null,
                      child: const Padding(padding: EdgeInsets.symmetric(horizontal: 10, vertical: 7), child: Icon(Icons.add_rounded, size: 16, color: Colors.white)),
                    ),
                  ]),
                ),
            ]),
          ]),
        ),
      ]),
    );
  }

  void _add(Shop s, ShopItem i) {
    final packs = shopRepo.list('Shop.PackOptions', 'Eco Cloth Bag,Sealed Box Pack');
    if (!i.hasVariants && packs.isEmpty) {
      shopCart.add(s, i);
      return;
    }
    showShopItemSheet(context, s, i);
  }
}

/// "Customize choice": pack size, packing preference, a note for the shop, quantity.
void showShopItemSheet(BuildContext context, Shop shop, ShopItem item) {
  final packs = shopRepo.list('Shop.PackOptions', 'Eco Cloth Bag,Sealed Box Pack');
  ShopVariant? variant = item.variants.isNotEmpty ? item.variants.first : null;
  String pack = packs.isNotEmpty ? packs.first : '';
  var qty = 1;
  final note = TextEditingController();
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (c) => StatefulBuilder(builder: (c, setS) {
      final unit = item.price + (variant?.delta ?? 0);
      Widget opt(bool on, String label, String? right, VoidCallback onTap) => GestureDetector(
            onTap: onTap,
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: on ? kTint : Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: on ? kBrand : kLine, width: on ? 1.6 : 1)),
              child: Row(children: [
                Icon(on ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, size: 19, color: kBrand),
                const SizedBox(width: 10),
                Expanded(child: Text(label, style: ts(13, weight: FontWeight.w700))),
                if (right != null) Text(right, style: ts(12, weight: FontWeight.w800, color: kBrandDark)),
              ]),
            ),
          );
      return shopScale(
        c,
        Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
          child: Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.88),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 54, height: 54, child: Stack(fit: StackFit.expand, children: [Container(color: kTint), if (item.image != null) NetImg(file: item.image, cacheWidth: 160)]))),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(app.tr('CUSTOMIZE CHOICE', 'தேர்வு செய்யுங்கள்'), style: ts(10, weight: FontWeight.w800, color: kBrand)), Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(15, weight: FontWeight.w800))])),
                GestureDetector(onTap: () => Navigator.pop(c), child: Container(width: 34, height: 34, decoration: const BoxDecoration(color: kTint, shape: BoxShape.circle), child: const Icon(Icons.close_rounded, size: 18))),
              ]),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (item.variants.isNotEmpty) ...[
                      Row(children: [Text(app.tr('Pack size', 'அளவு'), style: ts(13, weight: FontWeight.w800)), const SizedBox(width: 6), chipPill(app.tr('Required', 'அவசியம்'), bg: const Color(0xFFFCE8E6), fg: kRed)]),
                      const SizedBox(height: 8),
                      for (final v in item.variants) opt(variant?.id == v.id, v.label, rupee(item.price + v.delta), () => setS(() => variant = v)),
                    ],
                    if (packs.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(app.tr('Packing preference', 'பேக்கிங் விருப்பம்'), style: ts(13, weight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      for (final p in packs) opt(pack == p, p, null, () => setS(() => pack = p)),
                    ],
                    const SizedBox(height: 4),
                    Text(app.tr('Note for the shop (optional)', 'கடைக்கு குறிப்பு (விருப்பம்)'), style: ts(13, weight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: note,
                      maxLength: 120,
                      style: ts(13),
                      decoration: InputDecoration(isDense: true, counterText: '', hintText: app.tr('Fresh batch, call if brand is not available', 'புதிய பேட்ச், பிராண்ட் இல்லையென்றால் அழைக்கவும்'), hintStyle: ts(12, color: kMuted), filled: true, fillColor: kTintSoft, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kLine)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kLine))),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Container(
                  decoration: BoxDecoration(color: kTint, borderRadius: BorderRadius.circular(14)),
                  child: Row(children: [
                    GestureDetector(onTap: () => setS(() => qty = qty > 1 ? qty - 1 : 1), child: const Padding(padding: EdgeInsets.symmetric(horizontal: 12, vertical: 13), child: Icon(Icons.remove_rounded, size: 18, color: kBrand))),
                    Text('$qty', style: ts(15, weight: FontWeight.w800)),
                    GestureDetector(onTap: () => setS(() => qty = qty < shopCart.maxQty ? qty + 1 : qty), child: const Padding(padding: EdgeInsets.symmetric(horizontal: 12, vertical: 13), child: Icon(Icons.add_rounded, size: 18, color: kBrand))),
                  ]),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      shopCart.add(shop, item, variant: variant, pack: pack, note: note.text, qty: qty);
                      Navigator.pop(c);
                    },
                    child: Container(height: 48, alignment: Alignment.center, decoration: BoxDecoration(color: kBrand, borderRadius: BorderRadius.circular(14)), child: Text('${app.tr('Add Item', 'சேர்')} • ${rupee(unit * qty)}', style: ts(14, weight: FontWeight.w800, color: Colors.white))),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      );
    }),
  );
}
