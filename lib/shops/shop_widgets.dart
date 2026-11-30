import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../food/food_models.dart' show rupee;
import 'shop_cart.dart';
import 'shop_cart_screen.dart';
import 'shop_orders_screen.dart';
import 'shop_repo.dart';
import 'shop_slip.dart';

const String kShopsRoute = 'shops_home';

void shopMsg(BuildContext context, String text) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(content: Text(text, style: ts(12.5, weight: FontWeight.w700, color: Colors.white)), behavior: SnackBarBehavior.floating, backgroundColor: const Color(0xEB202124), duration: const Duration(seconds: 2)));
}

/// Tamil letters are wider than English ones: shrink the text a little when the app is in Tamil.
/// Solid page background (a see-through colour lets the black window show and makes the screen look dark).
const Color kShopBg = Color(0xFFF1F6FF);

Widget shopScale(BuildContext context, Widget child) {
  final sys = MediaQuery.textScalerOf(context).scale(1.0);
  final base = sys > 1.0 ? 1.0 : sys;
  return MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(base * (app.lang == 'ta' ? 0.88 : 1.0))), child: child);
}

double pickupSaving() => shopRepo.number('Shop.PickupSaving', 20);

/// [ Delivery | Store Pickup (Save Rs 20) ] - the same switch on the home, the store page and the bag.
class FulfilSwitch extends StatelessWidget {
  final bool compact;
  const FulfilSwitch({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([shopCart, app, shopRepo]),
      builder: (c, _) {
        final pick = shopCart.fulfil == 'Pickup';
        final save = pickupSaving();
        Widget seg(String id, String emoji, String text, bool on, Color color, {String? badge}) => Expanded(
              child: GestureDetector(
                onTap: () => shopCart.setFulfil(id),
                child: Container(
                  padding: EdgeInsets.symmetric(vertical: compact ? 8 : 9),
                  decoration: BoxDecoration(color: on ? color : Colors.transparent, borderRadius: BorderRadius.circular(14), boxShadow: on ? kSoftShadow : null),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(emoji, style: const TextStyle(fontSize: 14)),
                    const SizedBox(width: 5),
                    Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, weight: FontWeight.w800, color: on ? Colors.white : kInk))),
                    if (badge != null) ...[
                      const SizedBox(width: 4),
                      Container(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5), decoration: BoxDecoration(color: const Color(0xFFE6F4EA), borderRadius: BorderRadius.circular(20)), child: Text(badge, style: ts(8.5, weight: FontWeight.w800, color: kGreen))),
                    ],
                  ]),
                ),
              ),
            );
        return Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kBrandMid.withOpacity(0.6))),
          child: Row(children: [
            seg('Delivery', '🛵', app.tr('Delivery', 'டெலிவரி'), !pick, kBrand),
            seg('Pickup', '🏪', app.tr('Store Pickup', 'நேரில் எடுக்க'), pick, kGreen, badge: save > 0 ? app.tr('Save ${rupee(save)}', 'சேமிப்பு ${rupee(save)}') : null),
          ]),
        );
      },
    );
  }
}

/// Floating bag bar + bottom navigation (Home / Upload Slip / Bag / Orders). Put it in Scaffold.bottomNavigationBar.
class ShopBottom extends StatelessWidget {
  final int tab; // 0 home, 1 slip, 2 bag, 3 orders
  const ShopBottom({super.key, this.tab = 0});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([shopCart, app, shopRepo]),
      builder: (c, _) => Column(mainAxisSize: MainAxisSize.min, children: [
        if (!shopCart.isEmpty) _bar(c),
        _nav(c),
      ]),
    );
  }

  Widget _bar(BuildContext context) {
    final n = shopCart.count;
    final promo = shopRepo.cfg('Shop.PromoCode', 'APKSHOP50');
    final minBag = shopRepo.number('Shop.PromoMinBag', 199);
    final String sub;
    final sn = shopCart.shops.length;
    if (sn > 1) {
      sub = app.tr('$sn shops • $sn separate orders', '$sn கடைகள் • $sn தனி ஆர்டர்கள்');
    } else if (shopCart.itemsTotal >= minBag) {
      sub = app.tr('🎉 $promo applies in your bag!', '🎉 $promo உங்கள் பையில் பொருந்தும்!');
    } else {
      sub = app.tr('Add ${rupee(minBag - shopCart.itemsTotal)} more for the full $promo offer', '${rupee(minBag - shopCart.itemsTotal)} சேர்த்தால் முழு $promo சலுகை');
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
      child: GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ShopCartScreen())),
        child: Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(gradient: const LinearGradient(colors: [kBrand, kBrandDark]), borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: kBrandShadow, blurRadius: 16, offset: Offset(0, 6))]),
          child: Row(children: [
            Container(width: 36, height: 36, alignment: Alignment.center, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(12)), child: Text('$n', style: ts(14, weight: FontWeight.w800, color: Colors.white))),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${n == 1 ? app.tr('1 Item', '1 பொருள்') : app.tr('$n Items', '$n பொருட்கள்')} • ${rupee(shopCart.itemsTotal)}', style: ts(12.5, weight: FontWeight.w800, color: Colors.white)),
                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(10, color: kOnBrandSoft)),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                Text(app.tr('View Cart', 'பை பார்க்க'), style: ts(12, weight: FontWeight.w800, color: kBrandDark)),
                const SizedBox(width: 4),
                const Icon(Icons.arrow_forward_rounded, size: 14, color: kBrandDark),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _nav(BuildContext context) {
    Widget item(int i, IconData icon, String label, VoidCallback onTap, {int badge = 0}) {
      final on = tab == i;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Stack(clipBehavior: Clip.none, children: [
              Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4), decoration: BoxDecoration(color: on ? kTint : Colors.transparent, borderRadius: BorderRadius.circular(20)), child: Icon(icon, size: 19, color: on ? kBrand : kMuted)),
              if (badge > 0) Positioned(top: -3, right: 4, child: Container(constraints: const BoxConstraints(minWidth: 16), height: 16, padding: const EdgeInsets.symmetric(horizontal: 4), alignment: Alignment.center, decoration: BoxDecoration(color: kBrand, borderRadius: BorderRadius.circular(10)), child: Text('$badge', style: ts(9, weight: FontWeight.w800, color: Colors.white)))),
            ]),
            const SizedBox(height: 2),
            Text(label, style: ts(10, weight: on ? FontWeight.w800 : FontWeight.w600, color: on ? kBrand : kMuted)),
          ]),
        ),
      );
    }

    return Container(
      padding: EdgeInsets.fromLTRB(8, 7, 8, 6 + MediaQuery.of(context).padding.bottom),
      decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: kLine))),
      child: Row(children: [
        item(0, Icons.home_rounded, app.tr('Home', 'முகப்பு'), () => Navigator.popUntil(context, (r) => r.settings.name == kShopsRoute || r.isFirst)),
        item(1, Icons.upload_file_rounded, app.tr('Upload Slip', 'லிஸ்ட்'), () => showSlipSheet(context)),
        item(2, Icons.shopping_bag_rounded, app.tr('Bag', 'பை'), () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ShopCartScreen())), badge: shopCart.count),
        item(3, Icons.receipt_long_rounded, app.tr('Orders', 'ஆர்டர்கள்'), () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ShopOrdersScreen()))),
      ]),
    );
  }
}

/// White rounded card used all over the shops screens.
Widget shopBox({required Widget child, EdgeInsets padding = const EdgeInsets.all(14), Color color = Colors.white, Color border = kLine, double radius = 22, List<BoxShadow>? shadow}) {
  return Container(padding: padding, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius), border: Border.all(color: border), boxShadow: shadow), child: child);
}

Widget chipPill(String text, {Color bg = kTint, Color fg = kBrandDark, Color? border}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8), border: border == null ? null : Border.all(color: border)),
      child: Text(text, style: ts(10, weight: FontWeight.w800, color: fg)),
    );
