import 'dart:async';

import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../app_state.dart';
import '../auth/auth_guard.dart';
import '../auth/auth_service.dart';
import '../bus/bus_api.dart';
import '../food/food_models.dart' show rupee;
import '../food/food_widgets.dart' show NetImg;
import '../theme.dart';
import 'shop_address.dart';
import 'shop_cart.dart';
import 'shop_models.dart';
import 'shop_orders_screen.dart';
import 'shop_repo.dart';
import 'shop_widgets.dart';

double _n(dynamic v) => v is num ? v.toDouble() : (double.tryParse('${v ?? ''}') ?? 0);
String _s(dynamic v) => (v ?? '').toString();

/// Bag: shop-wise bills, delivery / pickup, payment. With [slipId] it pays the bill quote the shop sent for a list.
class ShopCartScreen extends StatefulWidget {
  final int? slipId;
  const ShopCartScreen({super.key, this.slipId});

  @override
  State<ShopCartScreen> createState() => _ShopCartScreenState();
}

class _ShopCartScreenState extends State<ShopCartScreen> {
  Map<String, dynamic>? _quote;
  Map<String, dynamic>? _slip;
  String? _quoteErr;
  String _tab = 'upi';
  String? _slot;
  final TextEditingController _note = TextEditingController();
  Timer? _timer;
  int _token = 0;
  bool _busy = false;
  Razorpay? _rzp;
  String? _rzpErr;

  bool get _slipMode => widget.slipId != null;

  @override
  void initState() {
    super.initState();
    shopCart.addListener(_changed);
    shopAddresses.addListener(_changed);
    if (!_slipMode) _note.text = shopCart.note;
    final slots = shopRepo.list('Shop.PickupSlots', 'ASAP,Within 30 mins,Within 1 hour');
    _slot = slots.isNotEmpty ? slots.first : null;
    if (auth.loggedIn) {
      shopAddresses.load();
      _fetchQuote();
    }
    if (_slipMode) _loadSlip();
  }

  @override
  void dispose() {
    shopCart.removeListener(_changed);
    shopAddresses.removeListener(_changed);
    _timer?.cancel();
    _rzp?.clear();
    _note.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 350), _fetchQuote);
    setState(() {});
  }

  Future<void> _loadSlip() async {
    try {
      final r = await BusApi.get('/shops/slips/${widget.slipId}');
      if (mounted && r is Map) {
        final sl = r['slip'] is Map ? Map<String, dynamic>.from(r['slip'] as Map) : Map<String, dynamic>.from(r);
        setState(() => _slip = sl);
        final f = _s(sl['fulfil']);
        if (f == 'Delivery' || f == 'Pickup') shopCart.setFulfil(f);
      }
    } catch (_) {}
  }

  Map<String, dynamic> _body() {
    final b = <String, dynamic>{'fulfil': shopCart.fulfil};
    if (_slipMode) {
      b['slipId'] = widget.slipId;
    } else {
      b['items'] = shopCart.itemsJson();
    }
    if (shopCart.fulfil == 'Delivery') b['addressId'] = shopAddresses.selectedId;
    return b;
  }

  Future<void> _fetchQuote() async {
    if (!auth.loggedIn || (!_slipMode && shopCart.isEmpty)) {
      if (mounted) setState(() => _quote = null);
      return;
    }
    final my = ++_token;
    try {
      final r = await BusApi.post('/shops/quote', _body());
      if (!mounted || my != _token) return;
      setState(() {
        _quote = r is Map ? Map<String, dynamic>.from(r) : null;
        _quoteErr = null;
      });
    } catch (e) {
      if (!mounted || my != _token) return;
      setState(() {
        _quote = null;
        _quoteErr = BusApi.friendly(e);
      });
    }
  }

  List<Map<String, dynamic>> get _shopBills => [for (final x in (_quote?['shops'] as List<dynamic>? ?? const <dynamic>[])) if (x is Map) Map<String, dynamic>.from(x)];
  List<Map<String, dynamic>> get _qLines => [for (final x in (_quote?['lines'] as List<dynamic>? ?? const <dynamic>[])) if (x is Map) Map<String, dynamic>.from(x)];
  Map<String, dynamic> get _sum => _quote?['summary'] is Map ? Map<String, dynamic>.from(_quote!['summary'] as Map) : <String, dynamic>{};

  List<String> get _tabs {
    final t = <String>[];
    if (shopRepo.flag('Shop.UpiEnabled', true)) t.add('upi');
    if (shopRepo.flag('Shop.CardEnabled', true)) t.add('card');
    if (shopRepo.flag('Shop.NetBankingEnabled', true)) t.add('nb');
    final cod = shopRepo.flag('Shop.CodEnabled', true) && (_quote == null || _sum['codAllowed'] == true);
    if (cod) t.add('cod');
    return t;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([shopCart, app, shopRepo, auth]),
      builder: (c, _) {
        final empty = !_slipMode && shopCart.isEmpty;
        final tabs = _tabs;
        if (tabs.isNotEmpty && !tabs.contains(_tab)) _tab = tabs.first;
        return shopScale(
          c,
          Scaffold(
            backgroundColor: kTint.withOpacity(0.45),
            appBar: AppBar(
              backgroundColor: Colors.white,
              elevation: 0,
              foregroundColor: kInk,
              title: Text(_slipMode ? app.tr('Pay shop bill', 'பில் செலுத்து') : app.tr('My Bag', 'என் பை'), style: ts(16, weight: FontWeight.w800)),
              actions: [if (!_slipMode && !empty) TextButton(onPressed: _busy ? null : () => shopCart.clear(), child: Text(app.tr('Clear', 'அழி'), style: ts(12.5, weight: FontWeight.w800, color: kRed)))],
            ),
            bottomNavigationBar: empty ? null : _payBar(),
            body: empty
                ? Center(child: Padding(padding: const EdgeInsets.all(30), child: Column(mainAxisSize: MainAxisSize.min, children: [const Text('🛍️', style: TextStyle(fontSize: 46)), const SizedBox(height: 10), Text(app.tr('Your bag is empty', 'உங்கள் பை காலியாக உள்ளது'), style: ts(15, weight: FontWeight.w800)), const SizedBox(height: 4), Text(app.tr('Add items from a shop or send your list.', 'கடையில் பொருட்களை சேர்க்கவும் அல்லது லிஸ்ட் அனுப்பவும்.'), textAlign: TextAlign.center, style: ts(12, color: kMuted))])))
                : ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
                    const FulfilSwitch(),
                    const SizedBox(height: 12),
                    if (_slipMode) _slipCard() else ...[for (final s in shopCart.shops) _shopCard(s)],
                    _fulfilBox(),
                    const SizedBox(height: 12),
                    _billBox(),
                    const SizedBox(height: 12),
                    _payBox(tabs),
                  ]),
          ),
        );
      },
    );
  }

  Widget _slipCard() {
    final sl = _slip;
    final name = sl == null ? '' : (app.lang == 'ta' && _s(sl['shopNameTa']).isNotEmpty ? _s(sl['shopNameTa']) : _s(sl['shopNameEn']));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: shopBox(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('📄 ${name.isEmpty ? app.tr('Your list', 'உங்கள் லிஸ்ட்') : name}', style: ts(14, weight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(app.tr('The shop priced your list. This is the exact bill.', 'கடை உங்கள் லிஸ்டுக்கு விலை கொடுத்துள்ளது. இதுவே சரியான பில்.'), style: ts(11.5, color: kMuted)),
          if (sl != null) ...[
            const SizedBox(height: 8),
            Row(children: [Expanded(child: Text(app.tr('Items bill', 'பொருட்கள் பில்'), style: ts(12.5, weight: FontWeight.w700))), Text(rupee(_n(sl['quoteAmount'])), style: ts(14, weight: FontWeight.w800))]),
            if (_s(sl['quoteNote']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('“${_s(sl['quoteNote'])}”', style: ts(11.5, color: kMuted))),
          ],
        ]),
      ),
    );
  }

  Widget _shopCard(Shop s) {
    final lines = shopCart.linesOf(s.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: shopBox(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Text('🏪', style: TextStyle(fontSize: 16)),
            const SizedBox(width: 6),
            Expanded(child: Text(s.name, style: ts(14, weight: FontWeight.w800))),
            Text(rupee(shopCart.totalOf(s.id)), style: ts(13, weight: FontWeight.w800, color: kBrandDark)),
          ]),
          if (!s.canOrder) Padding(padding: const EdgeInsets.only(top: 4), child: Text(app.tr('This shop is closed now. Remove its items or try later.', 'இந்த கடை மூடப்பட்டுள்ளது. பொருட்களை நீக்கவும் அல்லது பின்னர் முயற்சிக்கவும்.'), style: ts(11.5, weight: FontWeight.w700, color: kRed))),
          const Divider(height: 18, color: kLine),
          for (final l in lines) _lineRow(l),
        ]),
      ),
    );
  }

  Widget _lineRow(ShopLine l) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 46, height: 46, child: Stack(fit: StackFit.expand, children: [Container(color: kTint), if (l.image != null) NetImg(file: l.image, cacheWidth: 120)]))),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(12.5, weight: FontWeight.w800)),
            if (l.summary.isNotEmpty) Text(l.summary, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(10.5, color: kMuted)),
            const SizedBox(height: 3),
            Text(rupee(l.price * l.qty), style: ts(12.5, weight: FontWeight.w800)),
          ]),
        ),
        Container(
          decoration: BoxDecoration(color: kBrand, borderRadius: BorderRadius.circular(11)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            GestureDetector(onTap: _busy ? null : () => shopCart.dec(l), child: const Padding(padding: EdgeInsets.symmetric(horizontal: 9, vertical: 6), child: Icon(Icons.remove_rounded, size: 15, color: Colors.white))),
            Text('${l.qty}', style: ts(12.5, weight: FontWeight.w800, color: Colors.white)),
            GestureDetector(onTap: _busy ? null : () => shopCart.inc(l), child: const Padding(padding: EdgeInsets.symmetric(horizontal: 9, vertical: 6), child: Icon(Icons.add_rounded, size: 15, color: Colors.white))),
          ]),
        ),
      ]),
    );
  }

  Widget _fulfilBox() {
    final pick = shopCart.fulfil == 'Pickup';
    final slots = shopRepo.list('Shop.PickupSlots', 'ASAP,Within 30 mins,Within 1 hour');
    return shopBox(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (!pick) ...[
          Text('📍 ${app.tr('Deliver to', 'டெலிவரி முகவரி')}', style: ts(13, weight: FontWeight.w800)),
          const SizedBox(height: 8),
          const ShopAddressCard(),
        ] else ...[
          Text('🏪 ${app.tr('Pickup time', 'எடுக்கும் நேரம்')}', style: ts(13, weight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(spacing: 7, runSpacing: 7, children: [
            for (final sl in slots)
              GestureDetector(
                onTap: () => setState(() => _slot = sl),
                child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: _slot == sl ? kBrand : Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: _slot == sl ? kBrand : kBrandMid.withOpacity(0.7))), child: Text(sl, style: ts(12, weight: FontWeight.w800, color: _slot == sl ? Colors.white : kInk))),
              ),
          ]),
          const SizedBox(height: 8),
          Text(app.tr('You will get a pickup token. Show it at the counter.', 'எடுக்கும் டோக்கன் கிடைக்கும். கவுண்டரில் காட்டவும்.'), style: ts(11, color: kMuted)),
        ],
        if (!_slipMode) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            maxLength: 200,
            onChanged: (v) => shopCart.note = v,
            style: ts(13),
            decoration: InputDecoration(isDense: true, counterText: '', hintText: app.tr('Note for the shop (optional)', 'கடைக்கு குறிப்பு (விருப்பம்)'), hintStyle: ts(12, color: kMuted), filled: true, fillColor: kTintSoft, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kLine)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kLine))),
          ),
        ],
      ]),
    );
  }

  Widget _billBox() {
    if (!auth.loggedIn) {
      return shopBox(child: Row(children: [Expanded(child: Text(app.tr('Login to see the final bill with delivery and offers.', 'டெலிவரி, சலுகையுடன் இறுதி பில் பார்க்க உள்நுழையவும்.'), style: ts(12, color: kMuted))), TextButton(onPressed: () async { if (await requireLogin(context, whyEn: 'Please login to see your bill.', whyTa: 'பில் பார்க்க உள்நுழையவும்.')) _fetchQuote(); }, child: Text(app.tr('Login', 'உள்நுழை'), style: ts(12.5, weight: FontWeight.w800, color: kBrand)))]));
    }
    if (_quoteErr != null) return shopBox(child: Text(_quoteErr!, style: ts(12, weight: FontWeight.w700, color: kRed)));
    if (_quote == null) return shopBox(padding: const EdgeInsets.all(20), child: const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))));
    final sm = _sum;
    final bills = _shopBills;
    Widget row(String l, double v, {bool bold = false, bool neg = false, Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [Expanded(child: Text(l, style: ts(bold ? 14 : 12.5, weight: bold ? FontWeight.w800 : FontWeight.w600, color: color ?? (bold ? kInk : kMuted)))), Text('${neg ? '-' : ''}${rupee(v)}', style: ts(bold ? 15 : 12.5, weight: FontWeight.w800, color: color ?? kInk))]),
        );
    final promo = _s(sm['promoCode']);
    final disc = _n(sm['discount']);
    return shopBox(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(app.tr('Bill details', 'பில் விவரம்'), style: ts(13.5, weight: FontWeight.w800)),
        const SizedBox(height: 6),
        if (bills.length > 1)
          for (final b in bills) Padding(padding: const EdgeInsets.only(bottom: 4), child: Row(children: [Expanded(child: Text(_s(b['nameEn']), style: ts(12, weight: FontWeight.w700))), Text(rupee(_n(b['total'])), style: ts(12, weight: FontWeight.w800))])),
        if (bills.length > 1) const Divider(height: 14, color: kLine),
        row(app.tr('Items total', 'பொருட்கள் மொத்தம்'), _n(sm['itemsTotal'])),
        if (_n(sm['packingFee']) > 0) row(app.tr('Packing', 'பேக்கிங்'), _n(sm['packingFee'])),
        row(app.tr('Delivery', 'டெலிவரி'), _n(sm['deliveryFee'])),
        if (disc > 0) row('${app.tr('Offer', 'சலுகை')} ${promo.isNotEmpty ? '($promo)' : ''}', disc, neg: true, color: kGreen),
        const Divider(height: 14, color: kLine),
        row(app.tr('To pay', 'செலுத்த வேண்டியது'), _n(sm['grandTotal']), bold: true),
        if (_s(sm['problem']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_s(sm['problem']), style: ts(12, weight: FontWeight.w700, color: kRed))),
      ]),
    );
  }

  Widget _payBox(List<String> tabs) {
    if (tabs.isEmpty) return shopBox(child: Text(app.tr('No payment method is available now.', 'தற்போது பணம் செலுத்தும் முறை இல்லை.'), style: ts(12, color: kRed)));
    String label(String t) => t == 'upi' ? 'UPI' : (t == 'card' ? app.tr('Card', 'கார்டு') : (t == 'nb' ? app.tr('Net Banking', 'நெட் பேங்கிங்') : app.tr('Cash', 'பணம்')));
    final pick = shopCart.fulfil == 'Pickup';
    final info = _tab == 'cod'
        ? (pick ? app.tr('Pay cash at the shop counter when you collect.', 'எடுக்கும் போது கடையில் பணம் செலுத்தவும்.') : app.tr('Pay cash to the delivery person.', 'டெலிவரி செய்பவரிடம் பணம் செலுத்தவும்.'))
        : (_tab == 'upi' ? app.tr('Pay with any UPI app on the secure Razorpay screen.', 'பாதுகாப்பான Razorpay திரையில் UPI மூலம் செலுத்தவும்.') : (_tab == 'card' ? app.tr('Enter card details on the secure Razorpay screen. We never see them.', 'கார்டு விவரங்களை பாதுகாப்பான Razorpay திரையில் உள்ளிடவும்.') : app.tr('Choose your bank on the secure Razorpay screen.', 'பாதுகாப்பான Razorpay திரையில் வங்கியை தேர்வு செய்யவும்.')));
    return shopBox(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(app.tr('Payment', 'பணம் செலுத்த'), style: ts(13.5, weight: FontWeight.w800)),
        const SizedBox(height: 10),
        Row(children: [
          for (final t in tabs)
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _tab = t),
                child: Container(margin: const EdgeInsets.symmetric(horizontal: 3), padding: const EdgeInsets.symmetric(vertical: 10), alignment: Alignment.center, decoration: BoxDecoration(color: _tab == t ? kBrand : Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: _tab == t ? kBrand : kBrandMid.withOpacity(0.7))), child: Text(label(t), style: ts(11.5, weight: FontWeight.w800, color: _tab == t ? Colors.white : kInk))),
              ),
            ),
        ]),
        const SizedBox(height: 10),
        Row(children: [if (_tab != 'cod') const Icon(Icons.lock_rounded, size: 14, color: kGreen), if (_tab != 'cod') const SizedBox(width: 5), Expanded(child: Text(info, style: ts(11.5, color: kMuted)))]),
      ]),
    );
  }

  Widget _payBar() {
    final total = _n(_sum['grandTotal']);
    final can = _quote != null && _sum['canPlace'] == true && !_busy;
    return Container(
      padding: EdgeInsets.fromLTRB(16, 10, 16, 10 + MediaQuery.of(context).padding.bottom),
      decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: kLine))),
      child: Row(children: [
        Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [Text(app.tr('Total', 'மொத்தம்'), style: ts(10.5, color: kMuted)), Text(_quote == null ? '--' : rupee(total), style: ts(17, weight: FontWeight.w800))]),
        const SizedBox(width: 16),
        Expanded(
          child: GestureDetector(
            onTap: can || (!auth.loggedIn && !_busy) ? _place : null,
            child: Container(height: 50, alignment: Alignment.center, decoration: BoxDecoration(color: can || !auth.loggedIn ? kBrand : kBrandMid, borderRadius: BorderRadius.circular(16)), child: _busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)) : Text(!auth.loggedIn ? app.tr('Login to order', 'உள்நுழைந்து ஆர்டர்') : (_tab == 'cod' ? app.tr('Place Order', 'ஆர்டர் செய்') : app.tr('Pay ${rupee(total)}', '${rupee(total)} செலுத்து')), style: ts(14.5, weight: FontWeight.w800, color: Colors.white))),
          ),
        ),
      ]),
    );
  }

  Future<void> _place() async {
    if (_busy) return;
    if (!await requireLogin(context, whyEn: 'Please login to place your order.', whyTa: 'ஆர்டர் செய்ய உள்நுழையவும்.')) return;
    if (!mounted) return;
    if (_quote == null) {
      await _fetchQuote();
      if (_quote == null) return;
    }
    if (_sum['canPlace'] != true) {
      shopMsg(context, _s(_sum['problem']).isNotEmpty ? _s(_sum['problem']) : app.tr('Cannot place this order now.', 'இப்போது ஆர்டர் செய்ய முடியாது.'));
      return;
    }
    if (shopCart.fulfil == 'Delivery' && shopAddresses.selectedId == null) {
      shopMsg(context, app.tr('Add your delivery address first.', 'முதலில் டெலிவரி முகவரியை சேர்க்கவும்.'));
      if (!shopAddresses.loaded) await shopAddresses.load();
      if (mounted) showShopAddressSheet(context);
      return;
    }
    setState(() => _busy = true);
    try {
      final body = _body();
      body['pickupSlot'] = shopCart.fulfil == 'Pickup' ? _slot : null;
      body['note'] = _slipMode ? null : _note.text.trim();
      dynamic r;
      if (_tab == 'cod') {
        r = await BusApi.post('/shops/orders', body);
      } else {
        r = await _payOnline(body);
        if (r == null) {
          if (mounted) {
            setState(() => _busy = false);
            if (_rzpErr != null) shopMsg(context, _rzpErr!);
          }
          return;
        }
      }
      final orders = <Map<String, dynamic>>[];
      if (r is Map && r['orders'] is List) {
        for (final o in r['orders'] as List) {
          if (o is Map) orders.add(Map<String, dynamic>.from(o));
        }
      }
      final total = _n(_sum['grandTotal']);
      final pick = shopCart.fulfil == 'Pickup';
      final names = [for (final b in _shopBills) _s(b['nameEn'])];
      final paidOnline = _tab != 'cod';
      if (!_slipMode) shopCart.clear();
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => _ShopOrderSuccess(orders: orders, pickup: pick, total: total, paidOnline: paidOnline, shops: names)));
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        shopMsg(context, BusApi.friendly(e));
      }
    }
  }

  /// Server makes the Razorpay order from the bag, Razorpay takes the money, the server checks it and places the orders.
  Future<dynamic> _payOnline(Map<String, dynamic> body) async {
    _rzpErr = null;
    final c = await BusApi.post('/shops/pay/create', body);
    if (c is! Map) throw 'Could not start the payment.';
    final done = Completer<PaymentSuccessResponse?>();
    _rzp?.clear();
    final rz = Razorpay();
    _rzp = rz;
    rz.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse r) {
      if (!done.isCompleted) done.complete(r);
    });
    rz.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse r) {
      final m = (r.message ?? '').toString();
      _rzpErr = m.isEmpty || m.toLowerCase().contains('cancel') ? null : m;
      if (!done.isCompleted) done.complete(null);
    });
    rz.on(Razorpay.EVENT_EXTERNAL_WALLET, (ExternalWalletResponse r) {});
    final prefill = <String, dynamic>{'method': _tab == 'upi' ? 'upi' : (_tab == 'card' ? 'card' : 'netbanking')};
    final ph = auth.mobile.replaceAll(RegExp(r'\D'), '');
    if (ph.length >= 10) prefill['contact'] = ph.substring(ph.length - 10);
    final em = auth.email;
    if (em.contains('@')) prefill['email'] = em;
    rz.open(<String, dynamic>{
      'key': c['keyId'],
      'amount': c['amount'],
      'currency': 'INR',
      'order_id': c['rzpOrderId'],
      'name': 'I Love APK',
      'description': app.tr('Shop order', 'கடை ஆர்டர்'),
      'prefill': prefill,
      'theme': <String, dynamic>{'color': '#1A73E8'},
      'retry': <String, dynamic>{'enabled': true, 'max_count': 2},
    });
    final ok = await done.future;
    _rzp?.clear();
    _rzp = null;
    if (ok == null) return null;
    try {
      return await BusApi.post('/shops/pay/verify', <String, dynamic>{'rzpOrderId': ok.orderId, 'rzpPaymentId': ok.paymentId, 'signature': ok.signature});
    } catch (e) {
      // Money is paid and the webhook still places the order: never let the customer pay twice.
      final m = BusApi.friendly(e);
      if (!_slipMode) shopCart.clear();
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (dc) => AlertDialog(
            title: Text(app.tr('Payment received', 'பணம் பெறப்பட்டது')),
            content: Text(app.tr('$m\nPlease check My Orders in a minute. If no order appears, the amount is refunded automatically.', '$m\nஒரு நிமிடத்தில் ஆர்டர்களை பாருங்கள். ஆர்டர் இல்லையெனில் பணம் தானாக திரும்பும்.')),
            actions: [TextButton(onPressed: () => Navigator.pop(dc), child: const Text('OK'))],
          ),
        );
        if (mounted) Navigator.of(context).pop();
      }
      return null;
    }
  }
}

/// Order confirmed page. The shop must accept first - say so clearly.
class _ShopOrderSuccess extends StatelessWidget {
  final List<Map<String, dynamic>> orders;
  final bool pickup;
  final double total;
  final bool paidOnline;
  final List<String> shops;
  const _ShopOrderSuccess({required this.orders, required this.pickup, required this.total, required this.paidOnline, required this.shops});

  @override
  Widget build(BuildContext context) {
    final multi = orders.length > 1;
    final head = orders.isEmpty ? app.tr('Order Placed', 'ஆர்டர் செய்யப்பட்டது') : (multi ? app.tr('${orders.length} Orders Placed', '${orders.length} ஆர்டர்கள் செய்யப்பட்டன') : app.tr('Order #${_s(orders.first['orderNo'])} Placed', 'ஆர்டர் #${_s(orders.first['orderNo'])} செய்யப்பட்டது'));
    final mins = shopRepo.cfg('Shop.AcceptMinutes', '10');
    return shopScale(
      context,
      Scaffold(
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kBrand, Color(0xFF1557B0)])),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(22),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 84, height: 84, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: const Icon(Icons.check_rounded, size: 50, color: kGreen)),
                  const SizedBox(height: 16),
                  Text(head, textAlign: TextAlign.center, style: ts(21, weight: FontWeight.w800, color: Colors.white)),
                  const SizedBox(height: 6),
                  Text(app.tr('Waiting for the shop to accept (within $mins mins). Nothing moves until they accept. If they do not answer, it is cancelled and refunded.', 'கடை ஏற்கும் வரை காத்திருக்கவும் ($mins நிமிடத்துக்குள்). ஏற்காவிட்டால் ரத்தாகி பணம் திரும்பும்.'), textAlign: TextAlign.center, style: ts(12.5, color: Colors.white70, height: 1.4)),
                  const SizedBox(height: 18),
                  shopBox(
                    child: Column(children: [
                      if (shops.isNotEmpty) _kv(app.tr('Shop', 'கடை'), shops.join(', ')),
                      _kv(app.tr('Type', 'வகை'), pickup ? app.tr('Store pickup', 'கடையில் எடுக்க') : app.tr('Home delivery', 'வீட்டு டெலிவரி')),
                      _kv(app.tr('Amount', 'தொகை'), rupee(total)),
                      _kv(app.tr('Payment', 'பணம்'), paidOnline ? app.tr('Paid online (Razorpay)', 'ஆன்லைனில் செலுத்தப்பட்டது') : (pickup ? app.tr('Cash at pickup', 'எடுக்கும் போது பணம்') : app.tr('Cash on delivery', 'டெலிவரியில் பணம்'))),
                    ]),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: kBrand, padding: const EdgeInsets.symmetric(vertical: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                      onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute<void>(builder: (_) => ShopOrdersScreen(openOrderId: orders.length == 1 ? (orders.first['orderId'] as num?)?.toInt() : null))),
                      child: Text(app.tr('Track my order', 'ஆர்டரை கண்காணி'), style: ts(14.5, weight: FontWeight.w800, color: kBrand)),
                    ),
                  ),
                  TextButton(onPressed: () => Navigator.popUntil(context, (r) => r.settings.name == kShopsRoute || r.isFirst), child: Text(app.tr('Back to shops', 'கடைகளுக்கு திரும்பு'), style: ts(13, weight: FontWeight.w800, color: Colors.white))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(k, style: ts(12, color: kMuted)), const SizedBox(width: 12), Expanded(child: Text(v, textAlign: TextAlign.right, style: ts(12.5, weight: FontWeight.w800)))]));
}
