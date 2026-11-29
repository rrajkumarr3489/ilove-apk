import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../auth/auth_guard.dart';
import '../auth/auth_service.dart';
import '../bus/bus_api.dart';
import '../food/food_models.dart' show rupee;
import '../food/food_widgets.dart' show NetImg;
import '../theme.dart';
import 'shop_slip.dart';
import 'shop_widgets.dart';

double _n(dynamic v) => v is num ? v.toDouble() : (double.tryParse('${v ?? ''}') ?? 0);
String _s(dynamic v) => (v ?? '').toString();
List<Map<String, dynamic>> _rows(dynamic v) => [for (final x in (v as List<dynamic>? ?? const <dynamic>[])) if (x is Map) Map<String, dynamic>.from(x)];

String _shopName(Map<String, dynamic> o) {
  final ta = _s(o['shopNameTa']);
  return app.lang == 'ta' && ta.isNotEmpty ? ta : _s(o['shopNameEn']);
}

String _when(dynamic iso) {
  final d = DateTime.tryParse(_s(iso));
  if (d == null) return '';
  final l = d.toLocal();
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final h = l.hour % 12 == 0 ? 12 : l.hour % 12;
  return '${l.day} ${m[l.month - 1]}, $h:${l.minute.toString().padLeft(2, '0')} ${l.hour >= 12 ? 'PM' : 'AM'}';
}

String statusText(String s, {bool pickup = false}) {
  switch (s) {
    case 'Placed':
      return app.tr('Waiting for shop', 'கடை ஏற்க காத்திருக்கிறது');
    case 'Packing':
      return app.tr('Packing', 'பேக் செய்கிறார்கள்');
    case 'Ready':
      return pickup ? app.tr('Ready for pickup', 'எடுக்க தயார்') : app.tr('Packed', 'பேக் ஆனது');
    case 'OutForDelivery':
      return app.tr('Out for delivery', 'டெலிவரிக்கு வழியில்');
    case 'Completed':
      return app.tr('Completed', 'முடிந்தது');
    case 'Rejected':
      return app.tr('Rejected by shop', 'கடை நிராகரித்தது');
    case 'Cancelled':
      return app.tr('Cancelled', 'ரத்து');
    default:
      return s;
  }
}

Color statusColor(String s) {
  switch (s) {
    case 'Completed':
      return kGreen;
    case 'Rejected':
    case 'Cancelled':
      return kRed;
    case 'Placed':
      return const Color(0xFFB26A00);
    default:
      return kBrand;
  }
}

/// My orders + my lists (photo / typed lists sent to shops).
class ShopOrdersScreen extends StatefulWidget {
  final int? openOrderId;
  const ShopOrdersScreen({super.key, this.openOrderId});

  @override
  State<ShopOrdersScreen> createState() => _ShopOrdersScreenState();
}

class _ShopOrdersScreenState extends State<ShopOrdersScreen> {
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _slips = [];
  bool _loading = true;
  String? _err;
  String _tab = 'orders';
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _load();
    _poll = Timer.periodic(const Duration(seconds: 12), (_) => _load(silent: true));
    if (widget.openOrderId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ShopOrderScreen(orderId: widget.openOrderId!))).then((_) => _load(silent: true));
      });
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!auth.loggedIn) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final o = await BusApi.get('/shops/orders');
      final s = await BusApi.get('/shops/slips');
      if (!mounted) return;
      setState(() {
        _orders = _rows(o);
        _slips = _rows(s);
        _err = null;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          if (!silent) _err = BusApi.friendly(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([app, auth]),
      builder: (c, _) => shopScale(
        c,
        Scaffold(
          backgroundColor: kTint.withOpacity(0.45),
          appBar: AppBar(backgroundColor: Colors.white, elevation: 0, foregroundColor: kInk, title: Text(app.tr('My Orders', 'என் ஆர்டர்கள்'), style: ts(16, weight: FontWeight.w800))),
          body: !auth.loggedIn
              ? Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [Text(app.tr('Login to see your orders.', 'ஆர்டர்களை பார்க்க உள்நுழையவும்.'), style: ts(13, color: kMuted)), const SizedBox(height: 10), ElevatedButton(onPressed: () async { if (await requireLogin(context, whyEn: 'Please login to see your orders.', whyTa: 'ஆர்டர்களை பார்க்க உள்நுழையவும்.')) _load(); }, child: Text(app.tr('Login', 'உள்நுழை')))])))
              : Column(children: [
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBrandMid.withOpacity(0.7))),
                    child: Row(children: [_seg('orders', '🧾 ${app.tr('Orders', 'ஆர்டர்கள்')}'), _seg('lists', '📄 ${app.tr('My Lists', 'என் லிஸ்ட்')}')]),
                  ),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _load,
                      child: _loading
                          ? ListView(children: const [SizedBox(height: 120), Center(child: CircularProgressIndicator())])
                          : (_tab == 'orders' ? _ordersList() : _slipsList()),
                    ),
                  ),
                ]),
        ),
      ),
    );
  }

  Widget _seg(String id, String label) {
    final on = _tab == id;
    return Expanded(child: GestureDetector(onTap: () => setState(() => _tab = id), child: Container(padding: const EdgeInsets.symmetric(vertical: 10), alignment: Alignment.center, decoration: BoxDecoration(color: on ? kBrand : Colors.transparent, borderRadius: BorderRadius.circular(12)), child: Text(label, style: ts(12.5, weight: FontWeight.w800, color: on ? Colors.white : kInk)))));
  }

  Widget _empty(String t) => ListView(children: [const SizedBox(height: 90), Center(child: Text(_err ?? t, textAlign: TextAlign.center, style: ts(13, color: _err != null ? kRed : kMuted)))]);

  Widget _ordersList() {
    if (_orders.isEmpty) return _empty(app.tr('No orders yet.', 'இன்னும் ஆர்டர்கள் இல்லை.'));
    return ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 24), children: [
      for (final o in _orders)
        GestureDetector(
          onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ShopOrderScreen(orderId: (o['orderId'] as num).toInt()))).then((_) => _load(silent: true)),
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            child: shopBox(
              child: Row(children: [
                ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 52, height: 52, child: Stack(fit: StackFit.expand, children: [Container(color: kTint, child: const Icon(Icons.storefront_rounded, color: kBrandMid)), if (_s(o['shopPicture']).isNotEmpty) NetImg(file: _s(o['shopPicture']), cacheWidth: 140)]))),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_shopName(o), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13.5, weight: FontWeight.w800)),
                    Text('#${_s(o['orderNo'])} • ${_s(o['itemCount'])} ${app.tr('items', 'பொருட்கள்')} • ${_when(o['createdAt'])}', style: ts(10.5, color: kMuted)),
                    const SizedBox(height: 4),
                    chipPill(statusText(_s(o['status']), pickup: _s(o['fulfil']) == 'Pickup'), bg: statusColor(_s(o['status'])).withOpacity(0.12), fg: statusColor(_s(o['status']))),
                  ]),
                ),
                Text(rupee(_n(o['totalAmount'])), style: ts(14, weight: FontWeight.w800)),
              ]),
            ),
          ),
        ),
    ]);
  }

  Widget _slipsList() {
    if (_slips.isEmpty) return _empty(app.tr('You have not sent any list yet.', 'இன்னும் லிஸ்ட் அனுப்பவில்லை.'));
    String st(String s) => s == 'Sent' ? app.tr('Waiting for bill', 'பில்லுக்கு காத்திருப்பு') : (s == 'Quoted' ? app.tr('Bill ready', 'பில் தயார்') : (s == 'Accepted' ? app.tr('Ordered', 'ஆர்டர் செய்யப்பட்டது') : (s == 'Declined' ? app.tr('Shop declined', 'கடை மறுத்தது') : (s == 'Expired' ? app.tr('Expired', 'காலாவதி') : app.tr('Cancelled', 'ரத்து')))));
    return ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 24), children: [
      for (final l in _slips)
        GestureDetector(
          onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ShopSlipScreen(slipId: (l['slipId'] as num).toInt()))).then((_) => _load(silent: true)),
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            child: shopBox(
              child: Row(children: [
                const Text('📄', style: TextStyle(fontSize: 26)),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_shopName(l), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13.5, weight: FontWeight.w800)), Text('#${_s(l['slipNo'])} • ${_when(l['createdAt'])}', style: ts(10.5, color: kMuted)), const SizedBox(height: 4), chipPill(st(_s(l['status'])), bg: _s(l['status']) == 'Quoted' ? const Color(0xFFE6F4EA) : kTint, fg: _s(l['status']) == 'Quoted' ? kGreen : kBrandDark)])),
                if (_s(l['status']) == 'Quoted') Text(rupee(_n(l['quoteAmount'])), style: ts(14, weight: FontWeight.w800)),
              ]),
            ),
          ),
        ),
    ]);
  }
}

/// One order: live tracking, token / OTP, call shop, cancel (before the shop accepts), rate.
class ShopOrderScreen extends StatefulWidget {
  final int orderId;
  const ShopOrderScreen({super.key, required this.orderId});

  @override
  State<ShopOrderScreen> createState() => _ShopOrderScreenState();
}

class _ShopOrderScreenState extends State<ShopOrderScreen> {
  Map<String, dynamic>? _o;
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _hist = [];
  String? _err;
  Timer? _poll;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
    _poll = Timer.periodic(const Duration(seconds: 6), (_) => _load());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await BusApi.get('/shops/orders/${widget.orderId}') as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _o = r['order'] is Map ? Map<String, dynamic>.from(r['order'] as Map) : null;
        _items = _rows(r['items']);
        _hist = _rows(r['history']);
        _err = null;
      });
    } catch (e) {
      if (mounted && _o == null) setState(() => _err = BusApi.friendly(e));
    }
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => AlertDialog(
        title: Text(app.tr('Cancel this order?', 'ஆர்டரை ரத்து செய்யவா?')),
        content: Text(app.tr('You can cancel only before the shop accepts. Paid amount is refunded.', 'கடை ஏற்கும் முன் மட்டுமே ரத்து செய்யலாம். செலுத்திய பணம் திரும்பும்.')),
        actions: [TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(app.tr('No', 'வேண்டாம்'))), TextButton(onPressed: () => Navigator.pop(dc, true), child: Text(app.tr('Yes, cancel', 'ஆம், ரத்து'), style: const TextStyle(color: kRed)))],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final r = await BusApi.post('/shops/orders/${widget.orderId}/cancel', <String, dynamic>{'reason': 'Cancelled by customer'});
      if (mounted) shopMsg(context, (r is Map && r['refunded'] == true) ? app.tr('Order cancelled. Refund started.', 'ரத்து செய்யப்பட்டது. பணம் திரும்ப தொடங்கியது.') : app.tr('Order cancelled.', 'ஆர்டர் ரத்து செய்யப்பட்டது.'));
      await _load();
    } catch (e) {
      if (mounted) shopMsg(context, BusApi.friendly(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _rate() async {
    var stars = 5;
    final cm = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => StatefulBuilder(
        builder: (dc, setD) => AlertDialog(
          title: Text(app.tr('Rate this shop', 'கடையை மதிப்பிடுங்கள்')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (var i = 1; i <= 5; i++) GestureDetector(onTap: () => setD(() => stars = i), child: Icon(i <= stars ? Icons.star_rounded : Icons.star_border_rounded, size: 36, color: const Color(0xFFF5B400)))]),
            const SizedBox(height: 8),
            TextField(controller: cm, maxLength: 200, decoration: InputDecoration(hintText: app.tr('Comment (optional)', 'கருத்து (விருப்பம்)'))),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(app.tr('Later', 'பின்னர்'))), TextButton(onPressed: () => Navigator.pop(dc, true), child: Text(app.tr('Submit', 'அனுப்பு')))],
        ),
      ),
    );
    final text = cm.text.trim();
    if (ok != true) return;
    try {
      await BusApi.post('/shops/orders/${widget.orderId}/rate', <String, dynamic>{'stars': stars, if (text.isNotEmpty) 'comment': text});
      if (mounted) shopMsg(context, app.tr('Thanks for rating!', 'மதிப்பீட்டுக்கு நன்றி!'));
      await _load();
    } catch (e) {
      if (mounted) shopMsg(context, BusApi.friendly(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = _o;
    return shopScale(
      context,
      Scaffold(
        backgroundColor: kTint.withOpacity(0.45),
        appBar: AppBar(backgroundColor: Colors.white, elevation: 0, foregroundColor: kInk, title: Text(o == null ? app.tr('Order', 'ஆர்டர்') : '#${_s(o['orderNo'])}', style: ts(16, weight: FontWeight.w800))),
        body: o == null ? Center(child: _err == null ? const CircularProgressIndicator() : Text(_err!, style: ts(13, color: kRed))) : _body(o),
      ),
    );
  }

  Widget _body(Map<String, dynamic> o) {
    final status = _s(o['status']);
    final pickup = _s(o['fulfil']) == 'Pickup';
    final steps = pickup ? ['Placed', 'Packing', 'Ready', 'Completed'] : ['Placed', 'Packing', 'Ready', 'OutForDelivery', 'Completed'];
    final dead = status == 'Rejected' || status == 'Cancelled';
    final idx = steps.indexOf(status);
    final phone = _s(o['shopPhone']);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
      shopBox(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Expanded(child: Text(_shopName(o), style: ts(15, weight: FontWeight.w800))), chipPill(statusText(status, pickup: pickup), bg: statusColor(status).withOpacity(0.12), fg: statusColor(status))]),
          const SizedBox(height: 4),
          Text('${pickup ? app.tr('Store pickup', 'கடையில் எடுக்க') : app.tr('Home delivery', 'வீட்டு டெலிவரி')} • ${_when(o['createdAt'])}', style: ts(11, color: kMuted)),
          if (status == 'Placed') Padding(padding: const EdgeInsets.only(top: 8), child: Text(app.tr('Waiting for the shop to accept. If they do not answer in time it is cancelled automatically.', 'கடை ஏற்க காத்திருக்கிறது. நேரத்தில் பதில் இல்லையெனில் தானாக ரத்தாகும்.'), style: ts(11.5, color: const Color(0xFFB26A00), height: 1.4))),
          if (status == 'Packing' && _s(o['prepMinutes']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(app.tr('Ready in about ${_s(o['prepMinutes'])} mins.', 'சுமார் ${_s(o['prepMinutes'])} நிமிடத்தில் தயார்.'), style: ts(12, weight: FontWeight.w700, color: kBrandDark))),
          if (status == 'Rejected' && _s(o['rejectReason']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_s(o['rejectReason']), style: ts(12, color: kRed))),
          if (!dead && status != 'Completed') ...[
            const SizedBox(height: 14),
            Row(children: [
              for (var i = 0; i < steps.length; i++) ...[
                Expanded(child: Column(children: [Container(width: 22, height: 22, decoration: BoxDecoration(color: i <= idx ? kBrand : kTint, shape: BoxShape.circle), child: Icon(i <= idx ? Icons.check_rounded : Icons.circle, size: i <= idx ? 14 : 6, color: i <= idx ? Colors.white : kBrandMid)), const SizedBox(height: 4), Text(statusText(steps[i], pickup: pickup), textAlign: TextAlign.center, maxLines: 2, style: ts(9, weight: i == idx ? FontWeight.w800 : FontWeight.w600, color: i <= idx ? kInk : kMuted))])),
              ],
            ]),
          ],
        ]),
      ),
      if (pickup && _s(o['pickupToken']).isNotEmpty && !dead && status != 'Completed') ...[const SizedBox(height: 12), _codeBox(app.tr('PICKUP TOKEN', 'டோக்கன்'), _s(o['pickupToken']), app.tr('Show this at the counter.', 'கவுண்டரில் காட்டவும்.'))],
      if (!pickup && _s(o['deliveryOtp']).isNotEmpty && (status == 'OutForDelivery' || status == 'Ready' || status == 'Packing') && !dead) ...[const SizedBox(height: 12), _codeBox(app.tr('DELIVERY OTP', 'டெலிவரி OTP'), _s(o['deliveryOtp']), app.tr('Tell this to the delivery person only when you receive the parcel.', 'பார்சல் கிடைத்த பிறகு மட்டும் டெலிவரி செய்பவரிடம் சொல்லவும்.'))],
      const SizedBox(height: 12),
      shopBox(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(app.tr('Items', 'பொருட்கள்'), style: ts(13.5, weight: FontWeight.w800)),
          const SizedBox(height: 8),
          for (final i in _items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${_s(i['qty'])}×', style: ts(12.5, weight: FontWeight.w800, color: kBrandDark)),
                const SizedBox(width: 8),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_s(i['nameEn']), style: ts(12.5, weight: FontWeight.w700)), if ([_s(i['variantText']), _s(i['packPref']), _s(i['itemNote'])].any((x) => x.isNotEmpty)) Text([for (final x in [_s(i['variantText']), _s(i['packPref']), _s(i['itemNote'])]) if (x.isNotEmpty) x].join(' • '), style: ts(10.5, color: kMuted))])),
                Text(rupee(_n(i['lineTotal'])), style: ts(12.5, weight: FontWeight.w800)),
              ]),
            ),
          const Divider(height: 16, color: kLine),
          _bill(app.tr('Items total', 'பொருட்கள் மொத்தம்'), _n(o['itemsTotal'])),
          if (_n(o['packingFee']) > 0) _bill(app.tr('Packing', 'பேக்கிங்'), _n(o['packingFee'])),
          _bill(app.tr('Delivery', 'டெலிவரி'), _n(o['deliveryFee'])),
          if (_n(o['discountAmount']) > 0) _bill(app.tr('Offer', 'சலுகை'), _n(o['discountAmount']), neg: true),
          const Divider(height: 16, color: kLine),
          _bill(app.tr('Total', 'மொத்தம்'), _n(o['totalAmount']), bold: true),
          const SizedBox(height: 4),
          Text('${_s(o['paymentMethod']) == 'COD' ? app.tr('Cash', 'பணம்') : app.tr('Online', 'ஆன்லைன்')} • ${_s(o['paymentStatus'])}', style: ts(11, color: kMuted)),
        ]),
      ),
      if (!pickup && _s(o['deliveryAddress']).isNotEmpty) ...[const SizedBox(height: 12), shopBox(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('📍 '), Expanded(child: Text(_s(o['deliveryAddress']), style: ts(12, height: 1.4)))]))],
      if (pickup && _s(o['branchAddress']).isNotEmpty) ...[const SizedBox(height: 12), shopBox(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('🏪 '), Expanded(child: Text(_s(o['branchAddress']), style: ts(12, height: 1.4)))]))],
      if (_hist.isNotEmpty) ...[
        const SizedBox(height: 12),
        shopBox(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(app.tr('Timeline', 'காலவரிசை'), style: ts(13.5, weight: FontWeight.w800)), const SizedBox(height: 8), for (final h in _hist) Padding(padding: const EdgeInsets.only(bottom: 6), child: Row(children: [Expanded(child: Text(statusText(_s(h['status']), pickup: pickup), style: ts(12, weight: FontWeight.w700))), Text(_when(h['createdAt']), style: ts(10.5, color: kMuted))]))])),
      ],
      const SizedBox(height: 14),
      Row(children: [
        if (phone.isNotEmpty) Expanded(child: OutlinedButton.icon(onPressed: () => launchUrl(Uri.parse('tel:$phone')), icon: const Icon(Icons.call_rounded, size: 16), label: Text(app.tr('Call shop', 'கடையை அழை')), style: OutlinedButton.styleFrom(foregroundColor: kBrand, padding: const EdgeInsets.symmetric(vertical: 13), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))))),
        if (phone.isNotEmpty && (status == 'Placed' || (status == 'Completed' && _o?['ratingStars'] == null))) const SizedBox(width: 10),
        if (status == 'Placed') Expanded(child: OutlinedButton(onPressed: _busy ? null : _cancel, style: OutlinedButton.styleFrom(foregroundColor: kRed, side: const BorderSide(color: kRed), padding: const EdgeInsets.symmetric(vertical: 13), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), child: Text(app.tr('Cancel order', 'ரத்து செய்')))),
        if (status == 'Completed' && o['ratingStars'] == null) Expanded(child: ElevatedButton(onPressed: _rate, style: ElevatedButton.styleFrom(backgroundColor: kBrand, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 13), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), child: Text(app.tr('Rate shop', 'மதிப்பிடு')))),
      ]),
    ]);
  }

  Widget _bill(String l, double v, {bool bold = false, bool neg = false}) => Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Row(children: [Expanded(child: Text(l, style: ts(bold ? 14 : 12, weight: bold ? FontWeight.w800 : FontWeight.w600, color: bold ? kInk : kMuted))), Text('${neg ? '-' : ''}${rupee(v)}', style: ts(bold ? 15 : 12.5, weight: FontWeight.w800, color: neg ? kGreen : kInk))]));

  Widget _codeBox(String label, String code, String hint) => shopBox(
        color: kTint,
        border: kBrandMid,
        child: Column(children: [Text(label, style: ts(10.5, weight: FontWeight.w800, color: kBrand)), const SizedBox(height: 4), Text(code, style: ts(30, weight: FontWeight.w800, color: kBrandDark)), const SizedBox(height: 2), Text(hint, textAlign: TextAlign.center, style: ts(11, color: kMuted))]),
      );
}
