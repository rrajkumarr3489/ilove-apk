import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../bus/bus_api.dart';
import '../food/food_models.dart' show rupee;
import '../food/food_widgets.dart' show NetImg;
import '../theme.dart';
import 'shop_orders_screen.dart' show statusText, statusColor;
import 'shop_widgets.dart';

double _n(dynamic v) => v is num ? v.toDouble() : (double.tryParse('${v ?? ''}') ?? 0);
String _s(dynamic v) => (v ?? '').toString();
bool _b(dynamic v) => v == true || v == 1 || _s(v).toLowerCase() == 'true';
List<Map<String, dynamic>> _rows(dynamic v) => [for (final x in (v as List<dynamic>? ?? const <dynamic>[])) if (x is Map) Map<String, dynamic>.from(x)];

/// Does this user own a shop? Used to show the "My Shop" entry on the shops home.
Future<bool> isShopOwner() async {
  try {
    final r = await BusApi.get('/shops/owner/me');
    return _rows(r).isNotEmpty;
  } catch (_) {
    return false;
  }
}

/// Shopkeeper app: orders (accept / ready / out / complete), lists (type the bill), items (stock, price, add).
class ShopOwnerScreen extends StatefulWidget {
  const ShopOwnerScreen({super.key});

  @override
  State<ShopOwnerScreen> createState() => _ShopOwnerScreenState();
}

class _ShopOwnerScreenState extends State<ShopOwnerScreen> {
  List<Map<String, dynamic>> _shops = [];
  int? _shopId;
  String _tab = 'orders';
  bool _history = false;
  bool _loading = true;
  String? _err;
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _orderItems = [];
  List<Map<String, dynamic>> _slips = [];
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _variants = [];
  Timer? _poll;
  bool _busy = false;

  Map<String, dynamic>? get _shop {
    for (final s in _shops) {
      if ((s['shopId'] as num?)?.toInt() == _shopId) return s;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _loadAll();
    _poll = Timer.periodic(const Duration(seconds: 12), (_) {
      if (!_busy) _loadAll(silent: true);
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _loadAll({bool silent = false}) async {
    try {
      final me = _rows(await BusApi.get('/shops/owner/me'));
      if (!mounted) return;
      _shops = me;
      if (_shopId == null || _shop == null) _shopId = me.isEmpty ? null : (me.first['shopId'] as num).toInt();
      if (_shopId != null) {
        final o = await BusApi.get('/shops/owner/orders', query: {'shopId': '$_shopId', 'scope': _history ? 'history' : 'active'}) as Map<String, dynamic>;
        final l = await BusApi.get('/shops/owner/slips', query: {'shopId': '$_shopId', 'scope': _history ? 'history' : 'open'});
        _orders = _rows(o['orders']);
        _orderItems = _rows(o['items']);
        _slips = _rows(l);
        if (_tab == 'items') await _loadItems();
      }
      if (mounted) {
        setState(() {
          _loading = false;
          _err = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          if (!silent) _err = BusApi.friendly(e);
        });
      }
    }
  }

  Future<void> _loadItems() async {
    final r = await BusApi.get('/shops/owner/shops/$_shopId/items') as Map<String, dynamic>;
    _items = _rows(r['items']);
    _variants = _rows(r['variants']);
  }

  Future<void> _act(Future<dynamic> Function() f, {String? ok}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await f();
      if (ok != null && mounted) shopMsg(context, ok);
    } catch (e) {
      if (mounted) shopMsg(context, BusApi.friendly(e));
    }
    if (mounted) setState(() => _busy = false);
    await _loadAll(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final sh = _shop;
    return ListenableBuilder(
      listenable: app,
      builder: (c, _) => shopScale(
        c,
        Scaffold(
          backgroundColor: kTint.withOpacity(0.45),
          appBar: AppBar(backgroundColor: Colors.white, elevation: 0, foregroundColor: kInk, title: Text(app.tr('My Shop', 'என் கடை'), style: ts(16, weight: FontWeight.w800))),
          body: _loading
              ? const Center(child: CircularProgressIndicator())
              : (_shops.isEmpty
                  ? Center(child: Padding(padding: const EdgeInsets.all(28), child: Text(_err ?? app.tr('No shop is linked to your account. Ask the admin to set you as the shop owner.', 'உங்கள் கணக்குடன் கடை இணைக்கப்படவில்லை. அட்மினிடம் கேளுங்கள்.'), textAlign: TextAlign.center, style: ts(13, color: kMuted))))
                  : Column(children: [
                      _head(sh!),
                      _tabsBar(sh),
                      Expanded(child: RefreshIndicator(onRefresh: _loadAll, child: _tab == 'orders' ? _ordersTab() : (_tab == 'lists' ? _listsTab() : _itemsTab()))),
                    ])),
          floatingActionButton: _tab == 'items' && _shopId != null ? FloatingActionButton.extended(backgroundColor: kBrand, foregroundColor: Colors.white, onPressed: () => _itemSheet(null), icon: const Icon(Icons.add_rounded), label: Text(app.tr('Add item', 'பொருள் சேர்'), style: ts(13, weight: FontWeight.w800, color: Colors.white))) : null,
        ),
      ),
    );
  }

  Widget _head(Map<String, dynamic> sh) {
    final open = _b(sh['isOpen']);
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Column(children: [
        if (_shops.length > 1)
          SizedBox(
            height: 34,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final s in _shops)
                GestureDetector(
                  onTap: () {
                    setState(() => _shopId = (s['shopId'] as num).toInt());
                    _loadAll();
                  },
                  child: Container(margin: const EdgeInsets.only(right: 7), padding: const EdgeInsets.symmetric(horizontal: 12), alignment: Alignment.center, decoration: BoxDecoration(color: s == sh ? kBrand : Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: kBrandMid)), child: Text(_s(s['nameEn']), style: ts(11.5, weight: FontWeight.w800, color: s == sh ? Colors.white : kInk))),
                ),
            ]),
          ),
        Row(children: [
          Expanded(child: Text(_s(sh['nameEn']), style: ts(15, weight: FontWeight.w800))),
          Text(open ? app.tr('Open', 'திறந்துள்ளது') : app.tr('Closed', 'மூடப்பட்டது'), style: ts(12, weight: FontWeight.w800, color: open ? kGreen : kRed)),
          Switch(value: open, activeColor: kGreen, onChanged: _busy ? null : (v) => _act(() => BusApi.post('/shops/owner/shops/$_shopId/open', <String, dynamic>{'isOpen': v}))),
        ]),
      ]),
    );
  }

  Widget _tabsBar(Map<String, dynamic> sh) {
    Widget t(String id, String label, int badge) {
      final on = _tab == id;
      return Expanded(
        child: GestureDetector(
          onTap: () async {
            setState(() => _tab = id);
            if (id == 'items') {
              try {
                await _loadItems();
              } catch (e) {
                if (mounted) shopMsg(context, BusApi.friendly(e));
              }
              if (mounted) setState(() {});
            }
          },
          child: Container(padding: const EdgeInsets.symmetric(vertical: 10), alignment: Alignment.center, decoration: BoxDecoration(color: on ? kBrand : Colors.transparent, borderRadius: BorderRadius.circular(12)), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Text(label, style: ts(12, weight: FontWeight.w800, color: on ? Colors.white : kInk)), if (badge > 0) ...[const SizedBox(width: 4), Container(padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1), decoration: BoxDecoration(color: kRed, borderRadius: BorderRadius.circular(10)), child: Text('$badge', style: ts(9.5, weight: FontWeight.w800, color: Colors.white)))]])),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBrandMid.withOpacity(0.7))),
      child: Row(children: [t('orders', app.tr('Orders', 'ஆர்டர்கள்'), (_n(sh['newOrders'])).toInt()), t('lists', app.tr('Lists', 'லிஸ்ட்'), (_n(sh['newSlips'])).toInt()), t('items', app.tr('Items', 'பொருட்கள்'), 0)]),
    );
  }

  Widget _histToggle() => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          for (final h in [false, true])
            GestureDetector(
              onTap: () {
                setState(() => _history = h);
                _loadAll();
              },
              child: Container(margin: const EdgeInsets.only(right: 7), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6), decoration: BoxDecoration(color: _history == h ? kBrand : Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: _history == h ? kBrand : kBrandMid)), child: Text(h ? app.tr('History', 'வரலாறு') : app.tr('Active', 'நடப்பில்'), style: ts(11.5, weight: FontWeight.w800, color: _history == h ? Colors.white : kInk))),
            ),
        ]),
      );

  // ---------- orders ----------
  Widget _ordersTab() {
    return ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 28), children: [
      _histToggle(),
      if (_orders.isEmpty) Padding(padding: const EdgeInsets.only(top: 70), child: Center(child: Text(app.tr('No orders.', 'ஆர்டர்கள் இல்லை.'), style: ts(13, color: kMuted)))),
      for (final o in _orders) _orderCard(o),
    ]);
  }

  Widget _orderCard(Map<String, dynamic> o) {
    final id = (o['orderId'] as num).toInt();
    final status = _s(o['status']);
    final pickup = _s(o['fulfil']) == 'Pickup';
    final its = [for (final i in _orderItems) if ((i['orderId'] as num?)?.toInt() == id) i];
    final phone = _s(o['contactPhone']);
    Widget btn(String label, Color color, VoidCallback f, {bool outline = false}) => Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: outline
                ? OutlinedButton(onPressed: _busy ? null : f, style: OutlinedButton.styleFrom(foregroundColor: color, side: BorderSide(color: color), padding: const EdgeInsets.symmetric(vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), child: Text(label, style: ts(12.5, weight: FontWeight.w800, color: color)))
                : ElevatedButton(onPressed: _busy ? null : f, style: ElevatedButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), child: Text(label, style: ts(12.5, weight: FontWeight.w800, color: Colors.white))),
          ),
        );
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: shopBox(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('#${_s(o['orderNo'])}', style: ts(14, weight: FontWeight.w800))),
            chipPill(statusText(status, pickup: pickup), bg: statusColor(status).withOpacity(0.12), fg: statusColor(status)),
          ]),
          Text('${pickup ? app.tr('Pickup', 'எடுக்க') : app.tr('Delivery', 'டெலிவரி')}${pickup && _s(o['pickupSlot']).isNotEmpty ? ' • ${_s(o['pickupSlot'])}' : ''} • ${_s(o['paymentMethod']) == 'COD' ? app.tr('Cash', 'பணம்') : app.tr('Paid online', 'ஆன்லைனில் செலுத்தியது')}', style: ts(11, color: kMuted)),
          if (_s(o['slipNo']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(app.tr('From list ${_s(o['slipNo'])} (bill quote)', 'லிஸ்ட் ${_s(o['slipNo'])} (பில்)'), style: ts(11, weight: FontWeight.w700, color: kBrandDark))),
          const Divider(height: 16, color: kLine),
          for (final i in its)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${_s(i['qty'])}×', style: ts(12.5, weight: FontWeight.w800, color: kBrandDark)),
                const SizedBox(width: 8),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_s(i['nameEn']), style: ts(12.5, weight: FontWeight.w700)), if ([_s(i['variantText']), _s(i['packPref']), _s(i['itemNote'])].any((x) => x.isNotEmpty)) Text([for (final x in [_s(i['variantText']), _s(i['packPref']), _s(i['itemNote'])]) if (x.isNotEmpty) x].join(' • '), style: ts(10.5, color: kMuted))])),
                Text(rupee(_n(i['lineTotal'])), style: ts(12, weight: FontWeight.w800)),
              ]),
            ),
          if (_s(o['customerNote']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('📝 ${_s(o['customerNote'])}', style: ts(11.5, color: kMuted))),
          const Divider(height: 16, color: kLine),
          Row(children: [Expanded(child: Text(app.tr('Total', 'மொத்தம்'), style: ts(12.5, weight: FontWeight.w700))), Text(rupee(_n(o['totalAmount'])), style: ts(14.5, weight: FontWeight.w800))]),
          if (!pickup && _s(o['deliveryAddress']).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('📍 ${_s(o['deliveryAddress'])}', style: ts(11.5, height: 1.4))),
          if (phone.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: GestureDetector(onTap: () => launchUrl(Uri.parse('tel:$phone')), child: Text('📞 ${_s(o['contactName'])} $phone', style: ts(12, weight: FontWeight.w800, color: kBrand)))),
          if (pickup && _s(o['pickupToken']).isNotEmpty && status != 'Completed') Padding(padding: const EdgeInsets.only(top: 6), child: Text('${app.tr('Token', 'டோக்கன்')}: ${_s(o['pickupToken'])}', style: ts(12.5, weight: FontWeight.w800, color: kBrandDark))),
          if (status == 'Placed' || status == 'Packing' || status == 'Ready' || status == 'OutForDelivery') ...[
            const SizedBox(height: 10),
            Row(children: [
              if (status == 'Placed') ...[btn(app.tr('Accept', 'ஏற்று'), kGreen, () => _accept(id)), btn(app.tr('Reject', 'நிராகரி'), kRed, () => _reject(id), outline: true)],
              if (status == 'Packing') btn(pickup ? app.tr('Ready for pickup', 'எடுக்க தயார்') : app.tr('Packed', 'பேக் ஆனது'), kBrand, () => _act(() => BusApi.post('/shops/owner/orders/$id/ready', <String, dynamic>{}))),
              if (status == 'Ready' && !pickup) btn(app.tr('Out for delivery', 'டெலிவரிக்கு அனுப்பு'), kBrand, () => _act(() => BusApi.post('/shops/owner/orders/$id/out', <String, dynamic>{}))),
              if ((status == 'Ready' && pickup) || status == 'OutForDelivery') btn(pickup ? app.tr('Handed over', 'ஒப்படைத்தேன்') : app.tr('Delivered (OTP)', 'டெலிவரி (OTP)'), kGreen, () => _complete(id, pickup)),
            ]),
          ],
        ]),
      ),
    );
  }

  Future<String?> _ask(String title, String hint, {TextInputType? type, String init = ''}) async {
    final c = TextEditingController(text: init);
    final r = await showDialog<String>(
      context: context,
      builder: (dc) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, autofocus: true, keyboardType: type, decoration: InputDecoration(hintText: hint)),
        actions: [TextButton(onPressed: () => Navigator.pop(dc), child: Text(app.tr('Cancel', 'ரத்து'))), TextButton(onPressed: () => Navigator.pop(dc, c.text.trim()), child: Text(app.tr('OK', 'சரி')))],
      ),
    );
    return r;
  }

  Future<void> _accept(int id) async {
    final r = await _ask(app.tr('Ready in how many minutes?', 'எத்தனை நிமிடத்தில் தயார்?'), '15', type: TextInputType.number, init: '15');
    if (r == null) return;
    final m = int.tryParse(r);
    _act(() => BusApi.post('/shops/owner/orders/$id/accept', <String, dynamic>{if (m != null && m > 0) 'prepMinutes': m}), ok: app.tr('Order accepted.', 'ஆர்டர் ஏற்கப்பட்டது.'));
  }

  Future<void> _reject(int id) async {
    final r = await _ask(app.tr('Reason for rejecting', 'நிராகரிக்கும் காரணம்'), app.tr('Item not available', 'பொருள் இல்லை'));
    if (r == null) return;
    _act(() => BusApi.post('/shops/owner/orders/$id/reject', <String, dynamic>{'reason': r.isEmpty ? 'Not available' : r}), ok: app.tr('Order rejected.', 'ஆர்டர் நிராகரிக்கப்பட்டது.'));
  }

  Future<void> _complete(int id, bool pickup) async {
    final r = await _ask(pickup ? app.tr('Pickup token (optional)', 'டோக்கன் (விருப்பம்)') : app.tr('Customer OTP', 'வாடிக்கையாளர் OTP'), pickup ? 'A12' : '1234', type: pickup ? TextInputType.text : TextInputType.number);
    if (r == null) return;
    _act(() => BusApi.post('/shops/owner/orders/$id/complete', <String, dynamic>{'code': r}), ok: app.tr('Order completed.', 'ஆர்டர் முடிந்தது.'));
  }

  // ---------- lists ----------
  Widget _listsTab() {
    return ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 28), children: [
      _histToggle(),
      if (_slips.isEmpty) Padding(padding: const EdgeInsets.only(top: 70), child: Center(child: Text(app.tr('No lists.', 'லிஸ்ட் இல்லை.'), style: ts(13, color: kMuted)))),
      for (final l in _slips) _slipCard(l),
    ]);
  }

  Widget _slipCard(Map<String, dynamic> l) {
    final id = (l['slipId'] as num).toInt();
    final status = _s(l['status']);
    final photo = _s(l['photoFile']);
    final text = _s(l['listText']);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: shopBox(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('📄 #${_s(l['slipNo'])}', style: ts(14, weight: FontWeight.w800))),
            chipPill(status == 'Sent' ? app.tr('New - send bill', 'புதிது - பில் அனுப்பு') : (status == 'Quoted' ? app.tr('Bill sent', 'பில் அனுப்பப்பட்டது') : status), bg: status == 'Sent' ? const Color(0xFFFEF7E0) : kTint, fg: status == 'Sent' ? const Color(0xFF8A5A00) : kBrandDark),
          ]),
          Text('${_s(l['fulfil']) == 'Pickup' ? app.tr('Pickup', 'எடுக்க') : app.tr('Delivery', 'டெலிவரி')} • ${_s(l['contactName'])} ${_s(l['contactPhone'])}', style: ts(11, color: kMuted)),
          if (photo.isNotEmpty) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () => showDialog<void>(context: context, builder: (dc) => Dialog(backgroundColor: Colors.black, insetPadding: const EdgeInsets.all(10), child: InteractiveViewer(child: SizedBox(height: 520, child: NetImg(file: photo, cacheWidth: 1600))))),
              child: ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox(height: 170, width: double.infinity, child: NetImg(file: photo, cacheWidth: 900))),
            ),
          ],
          if (text.isNotEmpty) ...[const SizedBox(height: 8), Container(width: double.infinity, padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: kTintSoft, borderRadius: BorderRadius.circular(12)), child: SelectableText(text, style: ts(12.5, height: 1.45)))],
          if (status == 'Quoted') Padding(padding: const EdgeInsets.only(top: 8), child: Text('${app.tr('Your bill', 'உங்கள் பில்')}: ${rupee(_n(l['quoteAmount']))}', style: ts(13, weight: FontWeight.w800))),
          if (status == 'Sent' || status == 'Quoted') ...[
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: Padding(padding: const EdgeInsets.only(right: 8), child: ElevatedButton(onPressed: _busy ? null : () => _quoteSheet(l), style: ElevatedButton.styleFrom(backgroundColor: kBrand, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), child: Text(status == 'Quoted' ? app.tr('Change bill', 'பில் மாற்று') : app.tr('Send bill', 'பில் அனுப்பு'), style: ts(12.5, weight: FontWeight.w800, color: Colors.white))))),
              Expanded(child: OutlinedButton(onPressed: _busy ? null : () => _decline(id), style: OutlinedButton.styleFrom(foregroundColor: kRed, side: const BorderSide(color: kRed), padding: const EdgeInsets.symmetric(vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), child: Text(app.tr('Cannot supply', 'இல்லை'), style: ts(12.5, weight: FontWeight.w800, color: kRed)))),
            ]),
          ],
        ]),
      ),
    );
  }

  Future<void> _quoteSheet(Map<String, dynamic> l) async {
    final id = (l['slipId'] as num).toInt();
    final amt = TextEditingController(text: _n(l['quoteAmount']) > 0 ? _n(l['quoteAmount']).toStringAsFixed(0) : '');
    final note = TextEditingController(text: _s(l['quoteNote']));
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => AlertDialog(
        title: Text(app.tr('Send bill to customer', 'வாடிக்கையாளருக்கு பில்')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: amt, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: app.tr('Items bill amount (₹)', 'பொருட்கள் பில் தொகை (₹)'), helperText: app.tr('Delivery fee is added automatically.', 'டெலிவரி கட்டணம் தானாக சேரும்.'))),
          TextField(controller: note, maxLength: 200, decoration: InputDecoration(labelText: app.tr('Note (optional)', 'குறிப்பு (விருப்பம்)'))),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(app.tr('Cancel', 'ரத்து'))), TextButton(onPressed: () => Navigator.pop(dc, true), child: Text(app.tr('Send', 'அனுப்பு')))],
      ),
    );
    final a = double.tryParse(amt.text.trim());
    final nt = note.text.trim();
    if (ok != true) return;
    if (a == null || a <= 0) {
      if (mounted) shopMsg(context, app.tr('Enter the bill amount.', 'பில் தொகையை உள்ளிடவும்.'));
      return;
    }
    _act(() => BusApi.post('/shops/owner/slips/$id/quote', <String, dynamic>{'amount': a, if (nt.isNotEmpty) 'note': nt}), ok: app.tr('Bill sent to the customer.', 'பில் அனுப்பப்பட்டது.'));
  }

  Future<void> _decline(int id) async {
    final r = await _ask(app.tr('Reason', 'காரணம்'), app.tr('Items not in stock', 'பொருட்கள் இல்லை'));
    if (r == null) return;
    _act(() => BusApi.post('/shops/owner/slips/$id/decline', <String, dynamic>{'reason': r.isEmpty ? 'Not available' : r}));
  }

  // ---------- items ----------
  Widget _itemsTab() {
    if (_items.isEmpty) return ListView(children: [Padding(padding: const EdgeInsets.only(top: 80), child: Center(child: Text(app.tr('No items yet. Tap "Add item".', 'பொருட்கள் இல்லை. "பொருள் சேர்" அழுத்தவும்.'), style: ts(13, color: kMuted))))]);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 90), children: [
      for (final i in _items)
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          child: shopBox(
            padding: const EdgeInsets.all(10),
            child: Row(children: [
              ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 56, height: 56, child: Stack(fit: StackFit.expand, children: [Container(color: kTint), if (_s(i['imageFile']).isNotEmpty) NetImg(file: _s(i['imageFile']), cacheWidth: 150)]))),
              const SizedBox(width: 10),
              Expanded(child: GestureDetector(onTap: () => _itemSheet(i), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_s(i['nameEn']), maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(13, weight: FontWeight.w800)), Text('${_s(i['section'])} • ${rupee(_n(i['price']))}', style: ts(11, color: kMuted)), Text(app.tr('Tap to edit', 'மாற்ற தட்டவும்'), style: ts(10, color: kBrand))]))),
              Column(children: [
                Switch(value: _b(i['inStock']), activeColor: kGreen, onChanged: _busy ? null : (v) => _act(() => BusApi.post('/shops/owner/items/${i['itemId']}/quick', <String, dynamic>{'inStock': v}))),
                Text(_b(i['inStock']) ? app.tr('In stock', 'உள்ளது') : app.tr('Out', 'இல்லை'), style: ts(9.5, weight: FontWeight.w800, color: _b(i['inStock']) ? kGreen : kRed)),
              ]),
            ]),
          ),
        ),
    ]);
  }

  Future<void> _itemSheet(Map<String, dynamic>? item) async {
    final editing = item != null;
    final it = item ?? <String, dynamic>{};
    final nameEn = TextEditingController(text: _s(it['nameEn']));
    final nameTa = TextEditingController(text: _s(it['nameTa']));
    final section = TextEditingController(text: _s(it['section']));
    final price = TextEditingController(text: editing ? _n(it['price']).toStringAsFixed(0) : '');
    final oldPrice = TextEditingController(text: editing && it['oldPrice'] != null ? _n(it['oldPrice']).toStringAsFixed(0) : '');
    final desc = TextEditingController(text: _s(it['descEn']));
    var image = _s(it['imageFile']);
    var best = _b(it['isBestseller']);
    var local = _b(it['isLocalRate']);
    var stock = editing ? _b(it['inStock']) : true;
    var uploading = false;
    final existing = editing ? [for (final v in _variants) if ((v['itemId'] as num?)?.toInt() == (it['itemId'] as num).toInt()) v] : <Map<String, dynamic>>[];
    final vars = <List<TextEditingController>>[for (final v in existing) [TextEditingController(text: _s(v['labelEn'])), TextEditingController(text: _n(v['priceDelta']).toStringAsFixed(0))]];
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (c) => StatefulBuilder(builder: (c, setS) {
        InputDecoration dec(String l, {String? h}) => InputDecoration(labelText: l, hintText: h, isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)));
        return shopScale(
          c,
          Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
            child: Container(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.92),
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(children: [Expanded(child: Text(editing ? app.tr('Edit item', 'பொருளை மாற்று') : app.tr('Add item', 'பொருள் சேர்'), style: ts(16, weight: FontWeight.w800))), if (editing) IconButton(onPressed: () async {
                  final okd = await showDialog<bool>(context: c, builder: (dc) => AlertDialog(title: Text(app.tr('Delete this item?', 'நீக்கவா?')), actions: [TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(app.tr('No', 'இல்லை'))), TextButton(onPressed: () => Navigator.pop(dc, true), child: Text(app.tr('Delete', 'நீக்கு'), style: const TextStyle(color: kRed)))]));
                  if (okd == true) {
                    try {
                      await BusApi.post('/shops/owner/items/${it['itemId']}/delete', <String, dynamic>{});
                      if (c.mounted) Navigator.pop(c, true);
                    } catch (e) {
                      if (c.mounted) shopMsg(c, BusApi.friendly(e));
                    }
                  }
                }, icon: const Icon(Icons.delete_outline_rounded, color: kRed))]),
                const SizedBox(height: 6),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(children: [
                      Row(children: [
                        GestureDetector(
                          onTap: uploading
                              ? null
                              : () async {
                                  final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1200, maxHeight: 1200, imageQuality: 80);
                                  if (x == null) return;
                                  setS(() => uploading = true);
                                  try {
                                    final r = await BusApi.postBytes('/shops/owner/image', await x.readAsBytes()) as Map<String, dynamic>;
                                    image = _s(r['file']);
                                  } catch (e) {
                                    if (c.mounted) shopMsg(c, BusApi.friendly(e));
                                  }
                                  setS(() => uploading = false);
                                },
                          child: ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox(width: 78, height: 78, child: Stack(fit: StackFit.expand, children: [Container(color: kTint, child: uploading ? const Center(child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.add_a_photo_rounded, color: kBrand)), if (image.isNotEmpty && !uploading) NetImg(file: image, cacheWidth: 200)]))),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Column(children: [TextField(controller: nameEn, decoration: dec(app.tr('Name (English)', 'பெயர் (English)'))), const SizedBox(height: 8), TextField(controller: nameTa, decoration: dec(app.tr('Name (Tamil, optional)', 'பெயர் (தமிழ்)')))])),
                      ]),
                      const SizedBox(height: 10),
                      Row(children: [Expanded(child: TextField(controller: price, keyboardType: TextInputType.number, decoration: dec(app.tr('Price ₹', 'விலை ₹')))), const SizedBox(width: 8), Expanded(child: TextField(controller: oldPrice, keyboardType: TextInputType.number, decoration: dec(app.tr('Old price ₹', 'பழைய விலை ₹'))))]),
                      const SizedBox(height: 10),
                      TextField(controller: section, decoration: dec(app.tr('Section', 'பிரிவு'), h: 'Rice, Oil, Snacks')),
                      const SizedBox(height: 10),
                      TextField(controller: desc, maxLength: 200, decoration: dec(app.tr('Short description', 'சிறு விளக்கம்'))),
                      SwitchListTile(contentPadding: EdgeInsets.zero, dense: true, value: stock, onChanged: (v) => setS(() => stock = v), title: Text(app.tr('In stock', 'கையிருப்பில் உள்ளது'), style: ts(13, weight: FontWeight.w700))),
                      SwitchListTile(contentPadding: EdgeInsets.zero, dense: true, value: best, onChanged: (v) => setS(() => best = v), title: Text(app.tr('Bestseller', 'அதிகம் விற்பனை'), style: ts(13, weight: FontWeight.w700))),
                      SwitchListTile(contentPadding: EdgeInsets.zero, dense: true, value: local, onChanged: (v) => setS(() => local = v), title: Text(app.tr('Local rate', 'உள்ளூர் விலை'), style: ts(13, weight: FontWeight.w700))),
                      Align(alignment: Alignment.centerLeft, child: Text(app.tr('Pack sizes (optional)', 'அளவுகள் (விருப்பம்)'), style: ts(13, weight: FontWeight.w800))),
                      for (var k = 0; k < vars.length; k++)
                        Padding(padding: const EdgeInsets.only(top: 8), child: Row(children: [Expanded(flex: 3, child: TextField(controller: vars[k][0], decoration: dec(app.tr('Label', 'பெயர்'), h: '1 kg'))), const SizedBox(width: 8), Expanded(flex: 2, child: TextField(controller: vars[k][1], keyboardType: const TextInputType.numberWithOptions(signed: true), decoration: dec(app.tr('+ ₹ extra', '+ கூடுதல் ₹')))), IconButton(onPressed: () => setS(() => vars.removeAt(k)), icon: const Icon(Icons.close_rounded, size: 18))])),
                      Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: () => setS(() => vars.add([TextEditingController(), TextEditingController(text: '0')])), icon: const Icon(Icons.add_rounded, size: 18), label: Text(app.tr('Add pack size', 'அளவு சேர்')))),
                    ]),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: kBrand, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                    onPressed: uploading
                        ? null
                        : () async {
                            final p = double.tryParse(price.text.trim());
                            if (nameEn.text.trim().isEmpty || p == null || p < 0) {
                              shopMsg(c, app.tr('Enter the name and price.', 'பெயர், விலையை உள்ளிடவும்.'));
                              return;
                            }
                            final body = <String, dynamic>{
                              'section': section.text.trim().isEmpty ? 'General' : section.text.trim(),
                              'nameEn': nameEn.text.trim(),
                              'nameTa': nameTa.text.trim(),
                              'descEn': desc.text.trim(),
                              'price': p,
                              'oldPrice': double.tryParse(oldPrice.text.trim()),
                              'imageFile': image,
                              'isBestseller': best,
                              'isLocalRate': local,
                              'inStock': stock,
                              'isActive': true,
                              'variants': [
                                for (final v in vars)
                                  if (v[0].text.trim().isNotEmpty) <String, dynamic>{'labelEn': v[0].text.trim(), 'priceDelta': double.tryParse(v[1].text.trim()) ?? 0},
                              ],
                            };
                            try {
                              if (editing) {
                                await BusApi.post('/shops/owner/shops/$_shopId/items/${it['itemId']}/update', body);
                              } else {
                                await BusApi.post('/shops/owner/shops/$_shopId/items', body);
                              }
                              if (c.mounted) Navigator.pop(c, true);
                            } catch (e) {
                              if (c.mounted) shopMsg(c, BusApi.friendly(e));
                            }
                          },
                    child: Text(app.tr('Save', 'சேமி'), style: ts(14.5, weight: FontWeight.w800, color: Colors.white)),
                  ),
                ),
              ]),
            ),
          ),
        );
      }),
    );
    if (saved == true) {
      try {
        await _loadItems();
      } catch (_) {}
      if (mounted) setState(() {});
    }
  }
}
