import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../food/food_models.dart' show rupee;
import '../food/food_widgets.dart' show NetImg;
import '../theme.dart';
import 'shop_cart.dart';
import 'shop_models.dart';
import 'shop_owner_screen.dart';
import '../auth/auth_service.dart';
import 'shop_repo.dart';
import 'shop_slip.dart';
import 'shop_store_screen.dart';
import 'shop_widgets.dart';

/// Shops home: search, slip upload banner, categories, nearby shops (design "Aruppukottai Local Shops").
class ShopsHomeScreen extends StatefulWidget {
  const ShopsHomeScreen({super.key});

  @override
  State<ShopsHomeScreen> createState() => _ShopsHomeScreenState();
}

class _ShopsHomeScreenState extends State<ShopsHomeScreen> {
  int _cat = 0; // 0 = all
  String _filter = 'all';
  bool _owner = false;
  final TextEditingController _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    shopRepo.restore();
    shopRepo.load();
    shopRepo.loadConfig();
    if (auth.loggedIn) {
      isShopOwner().then((v) {
        if (mounted && v) setState(() => _owner = true);
      });
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Shop> _list() {
    final q = _search.text.trim().toLowerCase();
    return [
      for (final s in shopRepo.shops)
        if ((_cat == 0 || s.categoryIds.contains(_cat)) &&
            (q.isEmpty || s.nameEn.toLowerCase().contains(q) || (s.nameTa ?? '').contains(q) || (s.categoryLabel ?? '').toLowerCase().contains(q) || (s.area ?? '').toLowerCase().contains(q)) &&
            (_filter == 'all' ||
                (_filter == 'near' && s.within1Km) ||
                (_filter == 'slip' && s.acceptsSlip) ||
                (_filter == 'open' && s.openNow) ||
                (_filter == 'cod' && s.cod)))
          s
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([shopRepo, app]),
      builder: (c, _) => shopScale(
        c,
        Scaffold(
          backgroundColor: kTint.withOpacity(0.45),
          bottomNavigationBar: const ShopBottom(tab: 0),
          body: SafeArea(
            bottom: false,
            child: RefreshIndicator(
              onRefresh: () => shopRepo.load(force: true),
              child: ListView(padding: EdgeInsets.zero, children: [
                _header(c),
                if (shopCartIsPickup()) _pickupCallout(),
                _slipHero(c),
                _categories(),
                _promo(c),
                _shops(c),
                const SizedBox(height: 24),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  bool shopCartIsPickup() => shopCart.fulfil == 'Pickup';

  Widget _header(BuildContext context) {
    final ta = app.lang == 'ta';
    Widget chip(String id, String label, {bool show = true}) {
      if (!show) return const SizedBox.shrink();
      final on = _filter == id;
      return Padding(
        padding: const EdgeInsets.only(right: 6),
        child: GestureDetector(
          onTap: () => setState(() => _filter = id),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: on ? kBrand : Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: on ? kBrand : kBrandMid.withOpacity(0.7)), boxShadow: on ? kSoftShadow : null),
            child: Text(label, style: ts(11.5, weight: on ? FontWeight.w800 : FontWeight.w600, color: on ? Colors.white : kInk)),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      decoration: BoxDecoration(color: kTint.withOpacity(0.95), border: const Border(bottom: BorderSide(color: kBrandMid, width: 0.5))),
      child: Column(children: [
        Row(children: [
          GestureDetector(onTap: () => Navigator.pop(context), child: Container(width: 38, height: 38, decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: kBrandMid.withOpacity(0.7))), child: const Icon(Icons.arrow_back_rounded, size: 18, color: kBrand))),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(app.tr('Aruppukottai', 'அருப்புக்கோட்டை'), style: ts(16, weight: FontWeight.w800)),
              Text(app.tr('Local shops near you', 'உங்கள் அருகிலுள்ள கடைகள்'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(11, color: kMuted)),
            ]),
          ),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: kBrandMid.withOpacity(0.7))),
            child: Row(children: [
              GestureDetector(onTap: () => app.setLang('ta'), child: Container(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5), decoration: BoxDecoration(color: ta ? kBrand : Colors.transparent, borderRadius: BorderRadius.circular(16)), child: Text('தமிழ்', style: ts(11, weight: FontWeight.w800, color: ta ? Colors.white : kMuted)))),
              GestureDetector(onTap: () => app.setLang('en'), child: Container(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5), decoration: BoxDecoration(color: !ta ? kBrand : Colors.transparent, borderRadius: BorderRadius.circular(16)), child: Text('English', style: ts(11, weight: FontWeight.w800, color: !ta ? Colors.white : kMuted)))),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        const FulfilSwitch(),
        if (_owner)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: GestureDetector(
              onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ShopOwnerScreen())),
              child: Container(width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 9), alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kBrandMid)), child: Text('🏪 ${app.tr('My Shop (shopkeeper)', 'என் கடை (கடைக்காரர்)')}', style: ts(12.5, weight: FontWeight.w800, color: kBrand))),
            ),
          ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBrandMid.withOpacity(0.7))),
              child: Row(children: [
                const Icon(Icons.search_rounded, size: 18, color: kBrand),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    style: ts(13),
                    decoration: InputDecoration(isDense: true, border: InputBorder.none, hintText: app.tr('Search maligai, medicals, textiles, rice...', 'மளிகை, மருந்தகம், ஜவுளி, அரிசி...'), hintStyle: ts(12.5, color: kMuted), contentPadding: const EdgeInsets.symmetric(vertical: 12)),
                  ),
                ),
                if (_search.text.isNotEmpty) GestureDetector(onTap: () => setState(() => _search.clear()), child: const Icon(Icons.close_rounded, size: 16, color: kMuted)),
              ]),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => showSlipSheet(context),
            child: Container(width: 44, height: 44, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBrandMid.withOpacity(0.7))), child: const Icon(Icons.photo_camera_rounded, size: 19, color: kBrand)),
          ),
        ]),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            chip('all', app.tr('All Shops', 'அனைத்து கடைகள்')),
            chip('near', '📍 ${app.tr('Within 1 km', '1 கி.மீ. உள்ளே')}', show: shopRepo.hasDistance),
            chip('slip', '📄 ${app.tr('Accepts Slip/Photo', 'லிஸ்ட்/போட்டோ ஏற்கும்')}'),
            chip('open', '🟢 ${app.tr('Open Now', 'இப்போது திறந்துள்ளது')}'),
            chip('cod', '💵 COD'),
          ]),
        ),
      ]),
    );
  }

  Widget _pickupCallout() => Container(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(color: const Color(0xFFE6F4EA), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFB7E1C1))),
        child: Row(children: [
          const Icon(Icons.circle, size: 8, color: kGreen),
          const SizedBox(width: 8),
          Expanded(child: Text(app.tr('Store Pickup Active • Skip the queue at the counter', 'நேரில் எடுக்கும் முறை • கவுண்டரில் காத்திருக்க வேண்டாம்'), style: ts(11, weight: FontWeight.w800, color: const Color(0xFF0D652D)))),
          if (pickupSaving() > 0) chipPill(app.tr('Save ${rupee(pickupSaving())}', 'சேமிப்பு ${rupee(pickupSaving())}'), bg: Colors.white, fg: kGreen, border: const Color(0xFFB7E1C1)),
        ]),
      );

  Widget _slipHero(BuildContext context) {
    final eta = shopRepo.cfg('Shop.QuoteEtaText', '~3 mins');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(gradient: const LinearGradient(colors: [kBrand, kBrandDark], begin: Alignment.topLeft, end: Alignment.bottomRight), borderRadius: BorderRadius.circular(24), boxShadow: const [BoxShadow(color: kBrandShadow, blurRadius: 18, offset: Offset(0, 8))]),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3), decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(20)), child: Text(app.tr('EASY LOCAL ORDERING', 'எளிய உள்ளூர் ஆர்டர்'), style: ts(9.5, weight: FontWeight.w800, color: Colors.white))),
              const SizedBox(height: 8),
              Text(app.tr('Order via Photo / Handwritten Slip / List', 'போட்டோ / கையெழுத்து லிஸ்ட் மூலம் ஆர்டர்'), style: ts(16.5, weight: FontWeight.w800, color: Colors.white, height: 1.25)),
              const SizedBox(height: 5),
              Text(app.tr('Don\'t search 1-by-1! Snap your maligai chittu or prescription, the shop sends the exact bill in $eta.', 'ஒவ்வொன்றாக தேட வேண்டாம்! உங்கள் மளிகை சீட்டு / மருந்து சீட்டை படம் எடுங்கள். கடைக்காரர் $eta ல் பில் அனுப்புவார்.'), style: ts(11, color: kOnBrandSoft, height: 1.4)),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () => showSlipSheet(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.cloud_upload_rounded, size: 16, color: kBrand),
                    const SizedBox(width: 6),
                    Text(app.tr('Upload List Now', 'லிஸ்ட் அனுப்பு'), style: ts(12.5, weight: FontWeight.w800, color: kBrandDark)),
                  ]),
                ),
              ),
            ]),
          ),
          const SizedBox(width: 10),
          Container(
            width: 78,
            height: 96,
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(app.tr('CHITTU', 'சீட்டு'), style: ts(8, weight: FontWeight.w800, color: kBrand)), const Icon(Icons.photo_camera_rounded, size: 10, color: kBrand)]),
              for (final t in const ['Ponni 5kg', 'Oil 1L', 'Dal 1kg'])
                Row(children: [const Icon(Icons.circle, size: 5, color: kGreen), const SizedBox(width: 4), Text(t, style: ts(8, weight: FontWeight.w700))]),
              Container(width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 2), decoration: BoxDecoration(color: kTint, borderRadius: BorderRadius.circular(4)), child: Text(app.tr('Bill Quote', 'பில்'), textAlign: TextAlign.center, style: ts(8, weight: FontWeight.w800, color: kBrandDark))),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _categories() {
    final cats = shopRepo.categories;
    if (cats.isEmpty) return const SizedBox.shrink();
    Widget circle(int id, String label, Widget inner) {
      final on = _cat == id;
      return GestureDetector(
        onTap: () => setState(() => _cat = id),
        child: Container(
          width: 76,
          margin: const EdgeInsets.only(right: 10),
          child: Column(children: [
            Container(
              width: 62,
              height: 62,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: on ? kBrand : kBrandMid.withOpacity(0.6), width: on ? 2.4 : 1.2)),
              child: ClipOval(child: inner),
            ),
            const SizedBox(height: 5),
            Text(label, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: ts(10.5, weight: on ? FontWeight.w800 : FontWeight.w600, color: on ? kBrand : kInk, height: 1.15)),
          ]),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(app.tr('Explore by Category', 'வகைகள்'), style: ts(14.5, weight: FontWeight.w800)),
            Text(app.tr('Tap to filter', 'தேர்வு செய்ய'), style: ts(11, color: kMuted)),
          ]),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 98,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
            circle(0, app.tr('All', 'அனைத்தும்'), Container(color: kTint, child: const Icon(Icons.storefront_rounded, color: kBrand, size: 26))),
            for (final c in cats)
              circle(
                c.id,
                c.name,
                Stack(fit: StackFit.expand, children: [
                  Container(color: kTint, child: const Icon(Icons.store_mall_directory_rounded, color: kBrandMid, size: 24)),
                  if (c.image != null) NetImg(file: c.image, cacheWidth: 160),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }

  Widget _promo(BuildContext context) {
    final code = shopRepo.cfg('Shop.PromoCode', 'APKSHOP50');
    final full = shopRepo.number('Shop.PromoFull', 50);
    final minBag = shopRepo.number('Shop.PromoMinBag', 199);
    if (code.isEmpty || full <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: shopBox(
        padding: const EdgeInsets.all(12),
        radius: 18,
        border: kBrandMid.withOpacity(0.7),
        child: Row(children: [
          Container(width: 38, height: 38, decoration: BoxDecoration(color: kTint, borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.percent_rounded, size: 18, color: kBrand)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(app.tr('Flat ${rupee(full)} OFF on Shop Orders', 'கடை ஆர்டருக்கு ${rupee(full)} தள்ளுபடி'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, weight: FontWeight.w800)),
              Text(app.tr('Auto-applied in bag above ${rupee(minBag)}', '${rupee(minBag)} க்கு மேல் தானாக பொருந்தும்'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(10.5, color: kMuted)),
            ]),
          ),
          GestureDetector(
            onTap: () {
              Clipboard.setData(ClipboardData(text: code));
              shopMsg(context, app.tr('Code $code copied', '$code நகலெடுக்கப்பட்டது'));
            },
            child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7), decoration: BoxDecoration(color: kTint, borderRadius: BorderRadius.circular(12), border: Border.all(color: kBrandMid)), child: Row(mainAxisSize: MainAxisSize.min, children: [Text(code, style: ts(10.5, weight: FontWeight.w800, color: kBrand)), const SizedBox(width: 4), const Icon(Icons.copy_rounded, size: 11, color: kBrand)])),
          ),
        ]),
      ),
    );
  }

  Widget _shops(BuildContext context) {
    final list = _list();
    final pick = shopCartIsPickup();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(app.tr('Nearby Aruppukottai Shops', 'அருகிலுள்ள கடைகள்'), style: ts(16, weight: FontWeight.w800)),
              Text(app.tr('Upload a handwritten slip or pick items 1-by-1', 'லிஸ்ட் அனுப்புங்கள் அல்லது ஒவ்வொன்றாக தேர்வு செய்யுங்கள்'), style: ts(11, color: kMuted)),
            ]),
          ),
          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kBrandMid.withOpacity(0.7))), child: Text('${list.length} ${list.length == 1 ? app.tr('Shop', 'கடை') : app.tr('Shops', 'கடைகள்')}', style: ts(11, weight: FontWeight.w800, color: kBrand))),
        ]),
        const SizedBox(height: 12),
        if (shopRepo.loading && shopRepo.shops.isEmpty)
          const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
        else if (shopRepo.error != null && shopRepo.shops.isEmpty)
          shopBox(child: Column(children: [
            Text(shopRepo.error!, textAlign: TextAlign.center, style: ts(12.5, color: kMuted)),
            const SizedBox(height: 10),
            GestureDetector(onTap: () => shopRepo.load(force: true), child: Text(app.tr('Try again', 'மீண்டும் முயற்சி'), style: ts(13, weight: FontWeight.w800, color: kBrand))),
          ]))
        else if (list.isEmpty)
          shopBox(
            padding: const EdgeInsets.all(28),
            child: Column(children: [
              Text(app.tr('No matching shops found', 'கடைகள் இல்லை'), style: ts(13.5, weight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(app.tr('Reset the filters to see all shops', 'அனைத்து கடைகளையும் காண வடிகட்டிகளை நீக்கவும்'), style: ts(11.5, color: kMuted)),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () => setState(() {
                  _cat = 0;
                  _filter = 'all';
                  _search.clear();
                }),
                child: Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9), decoration: BoxDecoration(color: kBrand, borderRadius: BorderRadius.circular(12)), child: Text(app.tr('Show All Shops', 'அனைத்தையும் காட்டு'), style: ts(12, weight: FontWeight.w800, color: Colors.white))),
              ),
            ]),
          )
        else
          for (final s in list) _shopCard(context, s, pick),
      ]),
    );
  }

  void _open(Shop s, String tab) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ShopStoreScreen(shopId: s.id, tab: tab)));

  Widget _shopCard(BuildContext context, Shop s, bool pick) {
    final dist = s.distance;
    final where = [if (dist != null) '📍 $dist', if (s.area != null) s.area!].join(' • ');
    final eta = pick ? app.tr('Ready ${s.pickupEtaMin}m', '${s.pickupEtaMin} நிமி தயார்') : app.tr('${s.etaMin} mins', '${s.etaMin} நிமிடம்');
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: kBrandMid.withOpacity(0.6)), boxShadow: kSoftShadow),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        GestureDetector(
          onTap: () => _open(s, 'slip'),
          child: SizedBox(
            height: 156,
            child: Stack(fit: StackFit.expand, children: [
              Container(decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFD8E8FF), Color(0xFF5AA3FF)], begin: Alignment.topLeft, end: Alignment.bottomRight)), child: const Icon(Icons.storefront_rounded, size: 46, color: Colors.white54)),
              if (s.cover != null) NetImg(file: s.cover, cacheWidth: 700),
              Container(decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xD9020617), Color(0x33020617), Colors.transparent], begin: Alignment.bottomCenter, end: Alignment.topCenter))),
              if (!s.openNow) Container(color: const Color(0x99FFFFFF), alignment: Alignment.center, child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6), decoration: BoxDecoration(color: kInk, borderRadius: BorderRadius.circular(20)), child: Text(app.tr('CLOSED NOW', 'இப்போது மூடப்பட்டுள்ளது'), style: ts(11, weight: FontWeight.w800, color: Colors.white)))),
              Positioned(
                top: 10,
                left: 10,
                right: 10,
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  if (where.isNotEmpty) Flexible(child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: Colors.white.withOpacity(0.95), borderRadius: BorderRadius.circular(20)), child: Text(where, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(10, weight: FontWeight.w800, color: pick ? kGreen : kBrandDark)))) else const SizedBox.shrink(),
                  if (s.rating != null) Container(margin: const EdgeInsets.only(left: 6), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: kGreen, borderRadius: BorderRadius.circular(20)), child: Text('${s.rating!.toStringAsFixed(1)} ★', style: ts(11, weight: FontWeight.w800, color: Colors.white))),
                ]),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 10,
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (s.acceptsSlip) Container(margin: const EdgeInsets.only(bottom: 4), padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2), decoration: BoxDecoration(color: kBrand, borderRadius: BorderRadius.circular(7)), child: Text('📄 ${app.tr('Accepts Photo / List', 'போட்டோ / லிஸ்ட் ஏற்கும்')}', style: ts(9.5, weight: FontWeight.w800, color: Colors.white))),
                      Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15.5, weight: FontWeight.w800, color: Colors.white)),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)), child: Text(eta, style: ts(11, weight: FontWeight.w800))),
                ]),
              ),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(13),
          child: Column(children: [
            Row(children: [
              Expanded(child: Text(s.categoryLabel ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, weight: FontWeight.w600, color: kMuted))),
              Text(s.cod ? 'COD • UPI' : 'UPI', style: ts(11, weight: FontWeight.w800, color: kGreen)),
            ]),
            if ((s.offer ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Align(alignment: Alignment.centerLeft, child: Text('🏷️ ${s.offer}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(11, weight: FontWeight.w700, color: kBrandDark)))),
            const SizedBox(height: 10),
            Row(children: [
              if (s.acceptsSlip)
                Expanded(
                  child: GestureDetector(
                    onTap: () => _open(s, 'slip'),
                    child: Container(padding: const EdgeInsets.symmetric(vertical: 10), alignment: Alignment.center, decoration: BoxDecoration(color: kTint, borderRadius: BorderRadius.circular(13), border: Border.all(color: kBrandMid)), child: Text('📄 ${app.tr('Upload Slip / Photo', 'லிஸ்ட் / போட்டோ')}', style: ts(11.5, weight: FontWeight.w800, color: kBrandDark))),
                  ),
                ),
              if (s.acceptsSlip && s.acceptsCatalog) const SizedBox(width: 8),
              if (s.acceptsCatalog)
                Expanded(
                  child: GestureDetector(
                    onTap: () => _open(s, 'catalog'),
                    child: Container(padding: const EdgeInsets.symmetric(vertical: 10), alignment: Alignment.center, decoration: BoxDecoration(color: kBrand, borderRadius: BorderRadius.circular(13), boxShadow: const [BoxShadow(color: kBrandShadow, blurRadius: 10, offset: Offset(0, 4))]), child: Text('🛒 ${app.tr('Choose 1-by-1', 'ஒவ்வொன்றாக')}', style: ts(11.5, weight: FontWeight.w800, color: Colors.white))),
                  ),
                ),
            ]),
          ]),
        ),
      ]),
    );
  }
}
