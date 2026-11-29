import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../auth/auth_guard.dart';
import '../auth/auth_service.dart';
import '../bus/bus_api.dart';
import '../food/food_models.dart' show rupee;
import '../food/food_widgets.dart' show NetImg;
import '../theme.dart';
import 'shop_address.dart';
import 'shop_cart.dart';
import 'shop_cart_screen.dart';
import 'shop_models.dart';
import 'shop_repo.dart';
import 'shop_widgets.dart';

/// Opens the "send my list" page (the shop can be chosen there when [shop] is not given).
void showSlipSheet(BuildContext context, {Shop? shop}) {
  Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ShopSlipComposeScreen(shop: shop)));
}

class ShopSlipComposeScreen extends StatelessWidget {
  final Shop? shop;
  const ShopSlipComposeScreen({super.key, this.shop});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (c, _) => shopScale(
        c,
        Scaffold(
          backgroundColor: kTint.withOpacity(0.45),
          appBar: AppBar(backgroundColor: Colors.white, foregroundColor: kInk, elevation: 0.5, title: Text(app.tr('Send your list', 'உங்கள் லிஸ்ட் அனுப்பு'), style: ts(16, weight: FontWeight.w800))),
          body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: SlipComposer(shop: shop, replace: true)),
        ),
      ),
    );
  }
}

/// Photo / typed list -> sent to one shop, which answers with an exact bill. Used on the shop page and on the stand-alone page.
class SlipComposer extends StatefulWidget {
  final Shop? shop;
  final bool replace; // true when it is on its own page (the page is replaced by the status page)
  const SlipComposer({super.key, this.shop, this.replace = false});

  @override
  State<SlipComposer> createState() => _SlipComposerState();
}

class _SlipComposerState extends State<SlipComposer> {
  final TextEditingController _text = TextEditingController();
  XFile? _photo;
  Shop? _shop;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _shop = widget.shop;
    shopRepo.load();
    if (shopCart.fulfil == 'Delivery' && auth.loggedIn) shopAddresses.load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource src) async {
    try {
      final x = await ImagePicker().pickImage(source: src, maxWidth: 1600, maxHeight: 1600, imageQuality: 78);
      if (x != null && mounted) setState(() => _photo = x);
    } catch (_) {
      if (mounted) shopMsg(context, app.tr('Could not open the camera / gallery.', 'கேமரா / கேலரியை திறக்க முடியவில்லை.'));
    }
  }

  void _sample() {
    setState(() => _text.text = 'Ponni Rice 5kg - 1\nSunflower Oil 1L - 2\nToor Dal 1kg - 1\nSugar 1kg - 1\nTea powder 250g - 1');
  }

  Future<void> _send() async {
    final shop = _shop;
    if (shop == null) {
      shopMsg(context, app.tr('Choose a shop first.', 'முதலில் கடையை தேர்வு செய்யவும்.'));
      return;
    }
    if (_photo == null && _text.text.trim().isEmpty) {
      shopMsg(context, app.tr('Add a photo or type your list.', 'போட்டோ சேர்க்கவும் அல்லது லிஸ்ட் எழுதவும்.'));
      return;
    }
    if (!await requireLogin(context, whyEn: 'Please login to send your list to the shop.', whyTa: 'கடைக்கு லிஸ்ட் அனுப்ப உள்நுழையவும்.')) return;
    if (!mounted) return;
    final delivery = shopCart.fulfil == 'Delivery';
    if (delivery) {
      if (!shopAddresses.loaded) await shopAddresses.load();
      if (shopAddresses.selectedId == null) {
        if (mounted) {
          shopMsg(context, app.tr('Add your delivery address first.', 'முதலில் டெலிவரி முகவரியை சேர்க்கவும்.'));
          showShopAddressSheet(context);
        }
        return;
      }
    }
    setState(() => _sending = true);
    try {
      String? file;
      if (_photo != null) {
        final bytes = await _photo!.readAsBytes();
        final r = await BusApi.postBytes('/shops/image', bytes) as Map<String, dynamic>;
        file = (r['file'] ?? '').toString();
      }
      final r = await BusApi.post('/shops/slips', <String, dynamic>{
        'shopId': shop.id,
        'fulfil': shopCart.fulfil,
        'addressId': delivery ? shopAddresses.selectedId : null,
        'photoFile': file,
        'listText': _text.text.trim(),
      }) as Map<String, dynamic>;
      final slip = Map<String, dynamic>.from(r['slip'] as Map);
      final id = (slip['slipId'] as num).toInt();
      if (!mounted) return;
      final route = MaterialPageRoute<void>(builder: (_) => ShopSlipScreen(slipId: id));
      if (widget.replace) {
        Navigator.pushReplacement(context, route);
      } else {
        setState(() {
          _sending = false;
          _photo = null;
          _text.clear();
        });
        Navigator.push(context, route);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        shopMsg(context, BusApi.friendly(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([shopRepo, shopCart, app]),
      builder: (c, _) {
        final shops = [for (final s in shopRepo.shops) if (s.acceptsSlip && s.acceptsOrders) s];
        final eta = shopRepo.cfg('Shop.QuoteEtaText', '~3 mins');
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (widget.shop == null) ...[
            Text(app.tr('1. Choose a shop', '1. கடையை தேர்வு செய்'), style: ts(13.5, weight: FontWeight.w800)),
            const SizedBox(height: 8),
            if (shops.isEmpty)
              Text(app.tr('No shop is taking lists now.', 'இப்போது எந்த கடையும் லிஸ்ட் ஏற்கவில்லை.'), style: ts(12, color: kMuted))
            else
              SizedBox(
                height: 74,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (final s in shops)
                    GestureDetector(
                      onTap: s.openNow ? () => setState(() => _shop = s) : null,
                      child: Container(
                        width: 150,
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: _shop?.id == s.id ? kTint : Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _shop?.id == s.id ? kBrand : kLine, width: _shop?.id == s.id ? 1.8 : 1)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, weight: FontWeight.w800, color: s.openNow ? kInk : kMuted)),
                          const SizedBox(height: 2),
                          Text(s.openNow ? [if (s.distance != null) s.distance!, if (s.area != null) s.area!].join(' • ') : app.tr('Closed now', 'மூடப்பட்டுள்ளது'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(10.5, color: s.openNow ? kMuted : kRed)),
                        ]),
                      ),
                    ),
                ]),
              ),
            const SizedBox(height: 16),
            Text(app.tr('2. Add your list', '2. லிஸ்ட் சேர்க்கவும்'), style: ts(13.5, weight: FontWeight.w800)),
            const SizedBox(height: 8),
          ],
          shopBox(
            radius: 22,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(width: 40, height: 40, decoration: BoxDecoration(color: kTint, borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.upload_file_rounded, color: kBrand)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(app.tr('Order using your handwritten list', 'கையெழுத்து லிஸ்ட் மூலம் ஆர்டர்'), style: ts(13.5, weight: FontWeight.w800)),
                    Text(app.tr('Snap a photo, the shop sends the exact bill in $eta', 'போட்டோ எடுங்கள், கடைக்காரர் $eta ல் பில் அனுப்புவார்'), style: ts(11, color: kMuted)),
                  ]),
                ),
              ]),
              const SizedBox(height: 12),
              if (_photo != null)
                Stack(children: [
                  ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.file(File(_photo!.path), height: 170, width: double.infinity, fit: BoxFit.cover)),
                  Positioned(top: 8, right: 8, child: GestureDetector(onTap: () => setState(() => _photo = null), child: Container(width: 30, height: 30, decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle), child: const Icon(Icons.close_rounded, size: 17, color: Colors.white)))),
                ])
              else
                Row(children: [
                  Expanded(child: _pickTile(Icons.photo_camera_rounded, app.tr('Take Photo', 'போட்டோ எடு'), () => _pick(ImageSource.camera))),
                  const SizedBox(width: 10),
                  Expanded(child: _pickTile(Icons.photo_library_rounded, app.tr('From Gallery', 'கேலரியிலிருந்து'), () => _pick(ImageSource.gallery))),
                ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: Text(app.tr('Or type / paste your list', 'அல்லது லிஸ்ட்டை எழுதுங்கள் / ஒட்டுங்கள்'), style: ts(12, weight: FontWeight.w800))),
                GestureDetector(onTap: _sample, child: Text(app.tr('Use sample', 'மாதிரி'), style: ts(11.5, weight: FontWeight.w800, color: kBrand))),
              ]),
              const SizedBox(height: 6),
              TextField(
                controller: _text,
                maxLines: 5,
                minLines: 4,
                style: ts(13.5, height: 1.4),
                decoration: InputDecoration(
                  hintText: app.tr('Ponni Rice 5kg - 1\nSunflower Oil 1L - 2\nToor Dal 1kg - 1\n(You can paste a list copied from Excel too)', 'பொன்னி அரிசி 5 கிலோ - 1\nஎண்ணெய் 1 லிட்டர் - 2\nதுவரம் பருப்பு 1 கிலோ - 1\n(Excel லிருந்து நகலெடுத்த லிஸ்ட்டையும் ஒட்டலாம்)'),
                  hintStyle: ts(12, color: kMuted, height: 1.4),
                  filled: true,
                  fillColor: kTintSoft,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: kLine)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: kLine)),
                ),
              ),
              const SizedBox(height: 12),
              const FulfilSwitch(compact: true),
              if (shopCart.fulfil == 'Delivery') ...[const SizedBox(height: 10), const ShopAddressCard()],
              const SizedBox(height: 14),
              GestureDetector(
                onTap: _sending ? null : _send,
                child: Container(
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(gradient: const LinearGradient(colors: [kBrand, kBrandDark]), borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: kBrandShadow, blurRadius: 12, offset: Offset(0, 5))]),
                  child: _sending
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                      : Text(_shop == null ? app.tr('Send list to shop', 'கடைக்கு அனுப்பு') : app.tr('Send list to ${_shop!.short}', '${_shop!.short} கடைக்கு அனுப்பு'), style: ts(14.5, weight: FontWeight.w800, color: Colors.white)),
                ),
              ),
              const SizedBox(height: 8),
              Center(child: Text(app.tr('No payment now. Pay only after you accept the shop\'s bill.', 'இப்போது பணம் தேவையில்லை. கடை பில் அனுப்பிய பின் ஏற்றால் மட்டும் செலுத்தவும்.'), textAlign: TextAlign.center, style: ts(10.5, color: kMuted))),
            ]),
          ),
        ]);
      },
    );
  }

  Widget _pickTile(IconData icon, String label, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 18),
          decoration: BoxDecoration(color: kTint, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBrandMid, style: BorderStyle.solid)),
          child: Column(children: [Icon(icon, color: kBrand, size: 24), const SizedBox(height: 5), Text(label, style: ts(12, weight: FontWeight.w800, color: kBrandDark))]),
        ),
      );
}

/// Status of one list: waiting for the shop -> bill quote -> accept & pay.
class ShopSlipScreen extends StatefulWidget {
  final int slipId;
  const ShopSlipScreen({super.key, required this.slipId});

  @override
  State<ShopSlipScreen> createState() => _ShopSlipScreenState();
}

class _ShopSlipScreenState extends State<ShopSlipScreen> {
  Map<String, dynamic>? _s;
  String? _err;
  Timer? _t;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
    _t = Timer.periodic(const Duration(seconds: 6), (_) => _load());
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await BusApi.get('/shops/slips/${widget.slipId}') as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _s = r;
        _err = null;
      });
      final st = (r['status'] ?? '').toString();
      if (st != 'Sent' && st != 'Quoted') _t?.cancel();
    } catch (e) {
      if (mounted && _s == null) setState(() => _err = BusApi.friendly(e));
    }
  }

  Future<void> _close() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(app.tr('Cancel this list?', 'இந்த லிஸ்ட்டை ரத்து செய்யவா?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(app.tr('No', 'இல்லை'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(app.tr('Yes, cancel', 'ஆம், ரத்து'))),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await BusApi.post('/shops/slips/${widget.slipId}/close', <String, dynamic>{});
      await _load();
    } catch (e) {
      if (mounted) shopMsg(context, BusApi.friendly(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _call(String? phone) async {
    if (phone == null || phone.isEmpty) return;
    await launchUrl(Uri.parse('tel:$phone'));
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return ListenableBuilder(
      listenable: app,
      builder: (c, _) => shopScale(
        c,
        Scaffold(
          backgroundColor: kTint.withOpacity(0.45),
          appBar: AppBar(backgroundColor: Colors.white, foregroundColor: kInk, elevation: 0.5, title: Text(s == null ? app.tr('Your list', 'உங்கள் லிஸ்ட்') : '${app.tr('List', 'லிஸ்ட்')} ${s['slipNo']}', style: ts(16, weight: FontWeight.w800))),
          body: s == null
              ? Center(child: _err == null ? const CircularProgressIndicator() : Padding(padding: const EdgeInsets.all(24), child: Text(_err!, textAlign: TextAlign.center, style: ts(13, color: kMuted))))
              : ListView(padding: const EdgeInsets.all(16), children: [_body(s)]),
        ),
      ),
    );
  }

  Widget _body(Map<String, dynamic> s) {
    final st = (s['status'] ?? '').toString();
    final shopName = app.lang == 'ta' && (s['shopNameTa'] ?? '').toString().isNotEmpty ? s['shopNameTa'].toString() : (s['shopNameEn'] ?? '').toString();
    final phone = (s['shopPhone'] ?? '').toString();
    final amount = (s['quoteAmount'] as num?)?.toDouble();
    final note = (s['quoteNote'] ?? '').toString();
    final photo = (s['photoFile'] ?? '').toString();
    final text = (s['listText'] ?? '').toString();

    String title;
    String sub;
    IconData icon;
    Color color;
    switch (st) {
      case 'Quoted':
        title = app.tr('Bill is ready!', 'பில் தயார்!');
        sub = app.tr('$shopName sent the exact bill. Accept to pay and place the order.', '$shopName கடை பில் அனுப்பியது. ஏற்றுக்கொண்டு பணம் செலுத்துங்கள்.');
        icon = Icons.receipt_long_rounded;
        color = kGreen;
        break;
      case 'Accepted':
        title = app.tr('Order placed', 'ஆர்டர் செய்யப்பட்டது');
        sub = app.tr('You accepted the bill. Track it in Orders.', 'பில்லை ஏற்றுவிட்டீர்கள். ஆர்டர்கள் பக்கத்தில் பாருங்கள்.');
        icon = Icons.check_circle_rounded;
        color = kGreen;
        break;
      case 'Declined':
        title = app.tr('Shop could not fill this list', 'கடையால் இந்த லிஸ்ட்டை நிறைவேற்ற முடியவில்லை');
        sub = note.isEmpty ? app.tr('Please try another shop.', 'வேறு கடையை முயற்சிக்கவும்.') : note;
        icon = Icons.cancel_rounded;
        color = kRed;
        break;
      case 'Expired':
        title = app.tr('This list expired', 'இந்த லிஸ்ட் காலாவதியானது');
        sub = app.tr('The shop did not answer in time, or the quote time is over. Send it again.', 'கடை நேரத்தில் பதில் தரவில்லை அல்லது பில் நேரம் முடிந்தது. மீண்டும் அனுப்பவும்.');
        icon = Icons.timer_off_rounded;
        color = kRed;
        break;
      case 'Cancelled':
        title = app.tr('List cancelled', 'லிஸ்ட் ரத்து');
        sub = '';
        icon = Icons.cancel_rounded;
        color = kMuted;
        break;
      default:
        title = app.tr('Waiting for the shop...', 'கடைக்காரருக்காக காத்திருக்கிறோம்...');
        sub = app.tr('$shopName is checking your list and will send the exact bill. You will get a notification.', '$shopName உங்கள் லிஸ்ட்டை பார்த்து பில் அனுப்புவார். அறிவிப்பு வரும்.');
        icon = Icons.hourglass_top_rounded;
        color = kBrand;
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      shopBox(
        child: Column(children: [
          Container(width: 62, height: 62, decoration: BoxDecoration(color: color.withOpacity(0.12), shape: BoxShape.circle), child: Icon(icon, size: 30, color: color)),
          const SizedBox(height: 10),
          Text(title, textAlign: TextAlign.center, style: ts(16, weight: FontWeight.w800)),
          if (sub.isNotEmpty) ...[const SizedBox(height: 5), Text(sub, textAlign: TextAlign.center, style: ts(12, color: kMuted, height: 1.4))],
          if (st == 'Sent') ...[const SizedBox(height: 14), const ClipRRect(borderRadius: BorderRadius.all(Radius.circular(8)), child: LinearProgressIndicator(minHeight: 6, color: kBrand, backgroundColor: kTint))],
          if (st == 'Quoted' && amount != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: kTint, borderRadius: BorderRadius.circular(16)),
              child: Column(children: [
                Text(app.tr('Items total from the shop', 'கடையின் பொருட்கள் தொகை'), style: ts(11, color: kMuted)),
                Text(rupee(amount), style: ts(26, weight: FontWeight.w800, color: kBrandDark)),
                if (note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('"$note"', textAlign: TextAlign.center, style: ts(11.5, color: kInk))),
                const SizedBox(height: 4),
                Text(app.tr('Delivery / packing and offers are added at checkout.', 'டெலிவரி / பேக்கிங் மற்றும் சலுகை செக்அவுட்டில் சேரும்.'), textAlign: TextAlign.center, style: ts(10.5, color: kMuted)),
              ]),
            ),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ShopCartScreen(slipId: widget.slipId))).then((_) => _load()),
              child: Container(height: 50, alignment: Alignment.center, decoration: BoxDecoration(color: kGreen, borderRadius: BorderRadius.circular(16)), child: Text(app.tr('Accept & Pay', 'ஏற்று பணம் செலுத்து'), style: ts(15, weight: FontWeight.w800, color: Colors.white))),
            ),
            if ((s['quoteExpiresAt'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(app.tr('Quote valid for a limited time', 'பில் குறைந்த நேரம் மட்டும் செல்லும்'), style: ts(10.5, color: kMuted))),
          ],
        ]),
      ),
      const SizedBox(height: 12),
      shopBox(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(shopName, style: ts(14, weight: FontWeight.w800))),
            if (phone.isNotEmpty) GestureDetector(onTap: () => _call(phone), child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7), decoration: BoxDecoration(color: kTint, borderRadius: BorderRadius.circular(12)), child: Row(children: [const Icon(Icons.call_rounded, size: 14, color: kBrand), const SizedBox(width: 5), Text(app.tr('Call Shop', 'கடையை அழை'), style: ts(11.5, weight: FontWeight.w800, color: kBrand))]))),
          ]),
          const SizedBox(height: 4),
          Text((s['fulfil'] ?? '') == 'Pickup' ? app.tr('Store Pickup', 'நேரில் எடுக்க') : app.tr('Home Delivery', 'வீட்டு டெலிவரி'), style: ts(11.5, color: kMuted)),
          if (photo.isNotEmpty) ...[const SizedBox(height: 10), ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox(height: 180, width: double.infinity, child: NetImg(file: photo, cacheWidth: 900)))],
          if (text.isNotEmpty) ...[const SizedBox(height: 10), Container(width: double.infinity, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: kTintSoft, borderRadius: BorderRadius.circular(14)), child: Text(text, style: ts(12.5, height: 1.5)))],
        ]),
      ),
      if (st == 'Sent' || st == 'Quoted') ...[
        const SizedBox(height: 12),
        GestureDetector(
          onTap: _busy ? null : _close,
          child: Container(height: 46, alignment: Alignment.center, decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: kLine), color: Colors.white), child: Text(st == 'Quoted' ? app.tr('No thanks, close this list', 'வேண்டாம், லிஸ்ட்டை மூடு') : app.tr('Cancel this list', 'லிஸ்ட்டை ரத்து செய்'), style: ts(13, weight: FontWeight.w800, color: kRed))),
        ),
      ],
    ]);
  }
}
