import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../auth/auth_guard.dart';
import '../auth/auth_service.dart';
import '../bus/bus_api.dart';
import '../theme.dart';
import 'cart_screen.dart';
import 'food_cart.dart';
import 'food_models.dart';
import 'food_repo.dart';
import 'food_widgets.dart';

/// Running orders count for the badge on the "My Orders" tab.
final ValueNotifier<int> foodOrdersRunning = ValueNotifier<int>(0);

/// Bumped when an order is placed: the Food home then switches to the My Orders tab.
final ValueNotifier<int> foodOrdersRequest = ValueNotifier<int>(0);

double _n(dynamic v) => v is num ? v.toDouble() : (double.tryParse('${v ?? ''}') ?? 0);
String _s(dynamic v) => (v ?? '').toString();
List<Map<String, dynamic>> _rows(dynamic v) => [for (final x in (v as List<dynamic>? ?? const <dynamic>[])) if (x is Map) Map<String, dynamic>.from(x)];
String _hotelName(Map<String, dynamic> o) {
  final ta = _s(o['hotelNameTa']);
  return app.lang == 'ta' && ta.isNotEmpty ? ta : _s(o['hotelNameEn']);
}

String _day(dynamic iso) {
  final d = DateTime.tryParse(_s(iso));
  if (d == null) return '';
  final l = d.isUtc ? d.toLocal() : DateTime.tryParse('${_s(iso)}Z')?.toLocal() ?? d;
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final that = DateTime(l.year, l.month, l.day);
  final diff = today.difference(that).inDays;
  if (diff == 0) return app.tr('Today', 'இன்று');
  if (diff == 1) return app.tr('Yesterday', 'நேற்று');
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${l.day} ${m[l.month - 1]}';
}

Future<void> refreshFoodOrdersCount() async {
  if (!auth.loggedIn) {
    foodOrdersRunning.value = 0;
    return;
  }
  try {
    final r = _rows(await BusApi.get('/food/orders', query: {'top': '30'}));
    foodOrdersRunning.value = r.where((o) => o['isRunning'] == true).length;
  } catch (_) {}
}

const Color _kSkyBg = Color(0xFFF0F9FF);

/// The "My Orders" tab (it takes the place of "Explore" in Food & Hotels).
class FoodOrdersView extends StatefulWidget {
  const FoodOrdersView({super.key});

  @override
  State<FoodOrdersView> createState() => _FoodOrdersViewState();
}

class _FoodOrdersViewState extends State<FoodOrdersView> {
  List<Map<String, dynamic>> _orders = [];
  bool _loading = true;
  String? _err;
  String _filter = 'all';
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _load();
    _poll = Timer.periodic(const Duration(seconds: 10), (_) => _load(silent: true));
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
      final r = _rows(await BusApi.get('/food/orders', query: {'top': '50'}));
      if (!mounted) return;
      foodOrdersRunning.value = r.where((o) => o['isRunning'] == true).length;
      setState(() {
        _orders = r;
        _loading = false;
        _err = null;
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

  bool _isRunning(Map<String, dynamic> o) => o['isRunning'] == true;
  bool _isPickup(Map<String, dynamic> o) => _s(o['fulfilType']) == 'Pickup';

  List<Map<String, dynamic>> get _shown {
    switch (_filter) {
      case 'delivery':
        return _orders.where((o) => _isRunning(o) && !_isPickup(o)).toList();
      case 'pickup':
        return _orders.where((o) => _isRunning(o) && _isPickup(o)).toList();
      case 'done':
        return _orders.where((o) => !_isRunning(o)).toList();
      default:
        return _orders;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([app, auth]),
      builder: (c, _) {
        if (!auth.loggedIn) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('🧾', style: TextStyle(fontSize: 44)),
                const SizedBox(height: 8),
                Text(app.tr('Login to see your orders', 'ஆர்டர்களை பார்க்க உள்நுழையவும்'), style: ts(14, weight: FontWeight.w800)),
                const SizedBox(height: 12),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: kBrand, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12)),
                  onPressed: () async {
                    if (await requireLogin(context, whyEn: 'Please login to see your orders.', whyTa: 'ஆர்டர்களை பார்க்க உள்நுழையவும்.')) _load();
                  },
                  child: Text(app.tr('Login', 'உள்நுழை'), style: ts(13.5, weight: FontWeight.w800, color: Colors.white)),
                ),
              ]),
            ),
          );
        }
        final list = _shown;
        return RefreshIndicator(
          onRefresh: _load,
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 30), children: [
            _banner(),
            const SizedBox(height: 14),
            _chips(),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: CircularProgressIndicator()))
            else if (_err != null && _orders.isEmpty)
              Padding(padding: const EdgeInsets.only(top: 50), child: Center(child: Text(_err!, textAlign: TextAlign.center, style: ts(12.5, color: kRed))))
            else if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 50),
                child: Column(children: [const Text('🍽️', style: TextStyle(fontSize: 40)), const SizedBox(height: 6), Text(_orders.isEmpty ? app.tr('No orders yet. Order your first meal!', 'இன்னும் ஆர்டர்கள் இல்லை. முதல் ஆர்டர் செய்யுங்கள்!') : app.tr('No orders here.', 'இங்கே ஆர்டர்கள் இல்லை.'), textAlign: TextAlign.center, style: ts(13, color: kMuted))]),
              )
            else
              for (final o in list) Padding(padding: const EdgeInsets.only(bottom: 14), child: _card(o)),
          ]),
        );
      },
    );
  }

  Widget _banner() => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFE0F2FE), Colors.white]), borderRadius: BorderRadius.circular(20), border: Border.all(color: kBrandMid.withOpacity(0.8))),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(app.tr('Your Food & Hotel Orders', 'உங்கள் உணவு & ஹோட்டல் ஆர்டர்கள்'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14, weight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(app.tr('Live delivery tracking, counter pickup tokens & bills', 'நேரலை டெலிவரி நிலை, பார்சல் டோக்கன் & பில்'), style: ts(11, color: kMuted, height: 1.3)),
            ]),
          ),
          const SizedBox(width: 10),
          Container(width: 40, height: 40, decoration: BoxDecoration(color: kBrand, borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.restaurant_rounded, size: 19, color: Colors.white)),
        ]),
      );

  Widget _chips() {
    Widget chip(String id, String label, IconData icon) {
      final on = _filter == id;
      return GestureDetector(
        onTap: () => setState(() => _filter = id),
        child: Container(
          margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(color: on ? kBrand : Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: on ? kBrand : kBrandMid.withOpacity(0.8))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 13, color: on ? Colors.white : kBrand), const SizedBox(width: 6), Text(label, style: ts(12, weight: FontWeight.w800, color: on ? Colors.white : kInk))]),
        ),
      );
    }

    return SizedBox(
      height: 38,
      child: ListView(scrollDirection: Axis.horizontal, children: [
        chip('all', app.tr('All', 'அனைத்தும்'), Icons.grid_view_rounded),
        chip('delivery', app.tr('Out for Delivery', 'டெலிவரியில்'), Icons.delivery_dining_rounded),
        chip('pickup', app.tr('Self Pickup', 'நேரில் எடுக்க'), Icons.shopping_bag_outlined),
        chip('done', app.tr('Delivered', 'முடிந்தவை'), Icons.check_circle_outline_rounded),
      ]),
    );
  }

  // ---------- cards ----------
  String _statusText(Map<String, dynamic> o) {
    final pickup = _isPickup(o);
    switch (_s(o['status'])) {
      case 'Placed':
        return app.tr('Waiting for hotel', 'ஹோட்டல் ஏற்க காத்திருக்கிறது');
      case 'HotelAccepted':
        return app.tr('Preparing', 'தயாராகிறது');
      case 'LookingForDelivery':
        return app.tr('Finding delivery partner', 'டெலிவரி நபரை தேடுகிறோம்');
      case 'PartnerAssigned':
        return app.tr('Partner assigned', 'டெலிவரி நபர் நியமிக்கப்பட்டார்');
      case 'Ready':
        return pickup ? app.tr('Ready at Counter', 'கவுண்டரில் தயாராக உள்ளது') : app.tr('Packed • rider coming', 'பேக் ஆனது • ரைடர் வருகிறார்');
      case 'PickedUp':
        return app.tr('Out for Delivery', 'டெலிவரிக்கு புறப்பட்டது');
      case 'Delivered':
        return app.tr('Delivered', 'டெலிவரி ஆனது');
      case 'HotelRejected':
        return app.tr('Rejected by hotel', 'ஹோட்டல் நிராகரித்தது');
      case 'Cancelled':
        return app.tr('Cancelled', 'ரத்து செய்யப்பட்டது');
      default:
        return _s(o['status']);
    }
  }

  Widget _card(Map<String, dynamic> o) {
    if (_isRunning(o)) return _isPickup(o) ? _pickupCard(o) : _deliveryCard(o);
    return _historyCard(o);
  }

  Widget _head({required IconData icon, required Color iconBg, required Color iconFg, required Map<String, dynamic> o, required Widget badge}) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: 40, height: 40, decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(14), border: Border.all(color: iconFg.withOpacity(0.25))), child: Icon(icon, size: 19, color: iconFg)),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('#${_s(o['orderNo'])}', style: ts(11, weight: FontWeight.w800, color: kMuted)), Text(_hotelName(o), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, weight: FontWeight.w800))])),
        const SizedBox(width: 6),
        Flexible(flex: 0, child: badge),
      ]);

  Widget _summary(Map<String, dynamic> o) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: _kSkyBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE0F2FE))),
        child: Text('${_s(o['itemsText'])} • ${rupee(_n(o['totalAmount']))}${_payNote(o)}', style: ts(12, weight: FontWeight.w600, color: const Color(0xFF334155), height: 1.4)),
      );

  String _payNote(Map<String, dynamic> o) {
    final m = _s(o['paymentMethod']);
    if (m == 'COD') return ' • ${app.tr('Cash', 'பணம்')}';
    return _s(o['paymentStatus']) == 'Paid' ? ' • ${app.tr('Paid', 'செலுத்தப்பட்டது')}' : '';
  }

  Widget _btn(String label, IconData icon, VoidCallback f, {bool primary = true, Color? fg}) => GestureDetector(
        onTap: f,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
          decoration: BoxDecoration(color: primary ? kBrand : _kSkyBg, borderRadius: BorderRadius.circular(13), border: primary ? null : Border.all(color: kBrandMid.withOpacity(0.8))),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, size: 14, color: fg ?? (primary ? Colors.white : kBrandDark)), const SizedBox(width: 6), Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, weight: FontWeight.w800, color: fg ?? (primary ? Colors.white : kBrandDark))))]),
        ),
      );

  Widget _deliveryCard(Map<String, dynamic> o) {
    final st = _s(o['status']);
    // 3 steps: Accepted, Preparing, Out for delivery
    final done = st == 'Placed' ? 0 : (st == 'PickedUp' ? 2 : (st == 'Ready' ? 2 : 1));
    final active = st == 'PickedUp' ? 2 : (st == 'Placed' ? 0 : 1);
    final steps = [app.tr('Accepted', 'ஏற்றது'), app.tr('Preparing', 'தயாராகிறது'), app.tr('Out for Delivery', 'டெலிவரிக்கு')];
    final otp = _s(o['deliveryOtp']);
    final showOtp = otp.isNotEmpty && st != 'Placed';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: kBrand.withOpacity(0.6), width: 2), boxShadow: const [BoxShadow(color: Color(0x2200A4FF), blurRadius: 16, offset: Offset(0, 6))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _head(
          icon: Icons.delivery_dining_rounded,
          iconBg: const Color(0xFFE0F2FE),
          iconFg: kBrand,
          o: o,
          badge: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF6EE7B7))),
            child: Row(mainAxisSize: MainAxisSize.min, children: [Container(width: 7, height: 7, decoration: const BoxDecoration(color: Color(0xFF10B981), shape: BoxShape.circle)), const SizedBox(width: 5), Flexible(child: Text(_statusText(o), maxLines: 2, style: ts(10.5, weight: FontWeight.w800, color: const Color(0xFF047857))))]),
          ),
        ),
        const SizedBox(height: 14),
        Row(children: [
          for (var i = 0; i < 3; i++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: i < 2 ? 6 : 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(height: 6, decoration: BoxDecoration(color: i < done ? const Color(0xFF10B981) : (i == active ? kBrand : const Color(0xFFE2E8F0)), borderRadius: BorderRadius.circular(6))),
                  const SizedBox(height: 4),
                  Text('${i < done ? '✓' : (i == active ? '●' : '○')} ${steps[i]}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(10, weight: i == active ? FontWeight.w800 : FontWeight.w700, color: i < done ? const Color(0xFF047857) : (i == active ? kBrand : kMuted))),
                ]),
              ),
            ),
        ]),
        if (showOtp) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFE0F2FE), Color(0xFFF0F9FF)]), borderRadius: BorderRadius.circular(13), border: Border.all(color: kBrandMid)),
            child: Row(children: [
              const Icon(Icons.shield_outlined, size: 16, color: kBrand),
              const SizedBox(width: 6),
              Expanded(child: Text(app.tr('Delivery OTP', 'டெலிவரி OTP'), style: ts(12, weight: FontWeight.w700, color: const Color(0xFF334155)))),
              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(9), border: Border.all(color: kBrandMid)), child: Text('OTP: $otp', style: ts(13.5, weight: FontWeight.w800, color: kBrandDark))),
            ]),
          ),
        ],
        const SizedBox(height: 12),
        _summary(o),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _btn(app.tr('Call Rider', 'ரைடரை அழை'), Icons.phone_in_talk_rounded, () => _callRider(o))),
          const SizedBox(width: 10),
          Expanded(child: _btn(app.tr('View Bill', 'பில் பார்க்க'), Icons.receipt_long_rounded, () => showFoodBillSheet(context, (o['orderId'] as num).toInt()), primary: false)),
        ]),
        if (_s(o['status']) == 'Placed') ...[
          const SizedBox(height: 8),
          Center(child: GestureDetector(onTap: () => _cancel(o), child: Padding(padding: const EdgeInsets.all(6), child: Text(app.tr('Cancel order', 'ஆர்டரை ரத்து செய்'), style: ts(12, weight: FontWeight.w800, color: kRed))))),
        ],
      ]),
    );
  }

  Widget _pickupCard(Map<String, dynamic> o) {
    final token = _s(o['pickupToken']);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: kBrandMid.withOpacity(0.9)), boxShadow: kSoftShadow),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _head(
          icon: Icons.shopping_bag_outlined,
          iconBg: const Color(0xFFFFFBEB),
          iconFg: const Color(0xFFD97706),
          o: o,
          badge: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: const Color(0xFFFFFBEB), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFFCD34D))), child: Text('✓ ${_statusText(o)}', maxLines: 2, style: ts(10.5, weight: FontWeight.w800, color: const Color(0xFF92400E)))),
        ),
        if (token.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(color: _kSkyBg, borderRadius: BorderRadius.circular(13), border: Border.all(color: kBrandMid)),
            child: Row(children: [
              Expanded(child: Text(app.tr('Pickup Token', 'பிக்கப் டோக்கன்'), style: ts(12, weight: FontWeight.w800, color: kBrandDark))),
              Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3), decoration: BoxDecoration(color: kBrand, borderRadius: BorderRadius.circular(9)), child: Text('#$token', style: ts(13.5, weight: FontWeight.w800, color: Colors.white))),
            ]),
          ),
        ],
        const SizedBox(height: 12),
        _summary(o),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(flex: 3, child: _btn(app.tr('Show Pickup Token', 'டோக்கன் காட்டு'), Icons.qr_code_2_rounded, () => showPickupPass(context, (o['orderId'] as num).toInt()))),
          const SizedBox(width: 10),
          Expanded(flex: 2, child: _btn(app.tr('Directions', 'வழி'), Icons.turn_right_rounded, () => _directions(o), primary: false)),
        ]),
        if (_s(o['status']) == 'Placed') ...[
          const SizedBox(height: 8),
          Center(child: GestureDetector(onTap: () => _cancel(o), child: Padding(padding: const EdgeInsets.all(6), child: Text(app.tr('Cancel order', 'ஆர்டரை ரத்து செய்'), style: ts(12, weight: FontWeight.w800, color: kRed))))),
        ],
      ]),
    );
  }

  Widget _historyCard(Map<String, dynamic> o) {
    final st = _s(o['status']);
    final ok = st == 'Delivered';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: kBrandMid.withOpacity(0.8)), boxShadow: kSoftShadow),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFE2E8F0))), child: const Icon(Icons.ramen_dining_rounded, size: 19, color: Color(0xFF475569))),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('#${_s(o['orderNo'])} • ${_day(o['placedAt'])}', style: ts(11, weight: FontWeight.w700, color: kMuted)), Text(_hotelName(o), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, weight: FontWeight.w800))])),
          const SizedBox(width: 6),
          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: ok ? const Color(0xFFF1F5F9) : const Color(0xFFFEF2F2), borderRadius: BorderRadius.circular(20)), child: Text('${ok ? '✓ ' : ''}${_statusText(o)}', style: ts(10.5, weight: FontWeight.w700, color: ok ? const Color(0xFF334155) : kRed))),
        ]),
        const SizedBox(height: 12),
        Container(width: double.infinity, padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFF1F5F9))), child: Text('${rupee(_n(o['totalAmount']))} • ${_s(o['itemsText'])}', style: ts(12, weight: FontWeight.w600, color: const Color(0xFF334155), height: 1.4))),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(flex: 3, child: _btn(app.tr('Re-Order in 1 Tap', '1 டச்சில் மீண்டும்'), Icons.replay_rounded, () => reorderFood(context, (o['orderId'] as num).toInt()), primary: false)),
          const SizedBox(width: 10),
          Expanded(flex: 2, child: _btn(app.tr('Receipt', 'ரசீது'), Icons.receipt_rounded, () => showFoodBillSheet(context, (o['orderId'] as num).toInt()), primary: false, fg: const Color(0xFF334155))),
        ]),
        if (o['canRate'] == true) ...[
          const SizedBox(height: 8),
          Center(child: GestureDetector(onTap: () => _rate(o), child: Padding(padding: const EdgeInsets.all(6), child: Text('⭐ ${app.tr('Rate this order', 'ஆர்டரை மதிப்பிடுங்கள்')}', style: ts(12, weight: FontWeight.w800, color: kBrand))))),
        ],
      ]),
    );
  }

  // ---------- actions ----------
  void _msg(String m) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(behavior: SnackBarBehavior.floating, content: Text(m)));

  Future<Map<String, dynamic>?> _detail(Map<String, dynamic> o) async {
    try {
      final r = await BusApi.get('/food/orders/${o['orderId']}') as Map<String, dynamic>;
      return r['order'] is Map ? Map<String, dynamic>.from(r['order'] as Map) : null;
    } catch (e) {
      if (mounted) _msg(BusApi.friendly(e));
      return null;
    }
  }

  Future<void> _callRider(Map<String, dynamic> o) async {
    final d = await _detail(o);
    if (d == null) return;
    var phone = _s(d['partnerMobile']);
    var who = app.tr('rider', 'ரைடர்');
    if (phone.isEmpty) {
      phone = _s(d['hotelDeliveryPhone']);
      who = app.tr('hotel delivery', 'ஹோட்டல் டெலிவரி');
    }
    if (phone.isEmpty) {
      final hp = _s(d['hotelPhone']);
      if (hp.isNotEmpty && mounted) {
        final go = await showDialog<bool>(
          context: context,
          builder: (dc) => AlertDialog(
            title: Text(app.tr('Rider not assigned yet', 'ரைடர் இன்னும் நியமிக்கப்படவில்லை')),
            content: Text(app.tr('Call the hotel instead?', 'ஹோட்டலை அழைக்கவா?')),
            actions: [TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(app.tr('No', 'வேண்டாம்'))), TextButton(onPressed: () => Navigator.pop(dc, true), child: Text(app.tr('Call hotel', 'அழை')))],
          ),
        );
        if (go == true) launchUrl(Uri.parse('tel:$hp'));
      } else if (mounted) {
        _msg(app.tr('Rider is not assigned yet.', 'ரைடர் இன்னும் நியமிக்கப்படவில்லை.'));
      }
      return;
    }
    launchUrl(Uri.parse('tel:$phone'));
    if (mounted) _msg(app.tr('Calling $who...', '$who அழைக்கிறது...'));
  }

  Future<void> _directions(Map<String, dynamic> o) async {
    final d = await _detail(o);
    if (d == null) return;
    final lat = _s(d['hotelLatitude']);
    final lng = _s(d['hotelLongitude']);
    final q = lat.isNotEmpty && lng.isNotEmpty ? '$lat,$lng' : Uri.encodeComponent('${_s(d['hotelNameEn'])} ${_s(d['hotelAddressEn'])} Aruppukottai');
    await launchUrl(Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$q'), mode: LaunchMode.externalApplication);
  }

  Future<void> _cancel(Map<String, dynamic> o) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => AlertDialog(
        title: Text(app.tr('Cancel this order?', 'ஆர்டரை ரத்து செய்யவா?')),
        content: Text(app.tr('You can cancel only before the hotel accepts.', 'ஹோட்டல் ஏற்கும் முன் மட்டுமே ரத்து செய்யலாம்.')),
        actions: [TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(app.tr('No', 'வேண்டாம்'))), TextButton(onPressed: () => Navigator.pop(dc, true), child: Text(app.tr('Yes, cancel', 'ஆம், ரத்து'), style: const TextStyle(color: kRed)))],
      ),
    );
    if (ok != true) return;
    try {
      await BusApi.post('/food/orders/${o['orderId']}/cancel', <String, dynamic>{'reason': 'Cancelled by customer'});
      if (mounted) _msg(app.tr('Order cancelled.', 'ஆர்டர் ரத்து செய்யப்பட்டது.'));
      _load(silent: true);
    } catch (e) {
      if (mounted) _msg(BusApi.friendly(e));
    }
  }

  Future<void> _rate(Map<String, dynamic> o) async {
    var stars = 5;
    final cm = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => StatefulBuilder(
        builder: (dc, setD) => AlertDialog(
          title: Text(app.tr('Rate ${_hotelName(o)}', '${_hotelName(o)} மதிப்பீடு')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (var i = 1; i <= 5; i++) GestureDetector(onTap: () => setD(() => stars = i), child: Icon(i <= stars ? Icons.star_rounded : Icons.star_border_rounded, size: 36, color: const Color(0xFFF5B400)))]),
            TextField(controller: cm, maxLength: 200, decoration: InputDecoration(hintText: app.tr('Comment (optional)', 'கருத்து (விருப்பம்)'))),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(app.tr('Later', 'பின்னர்'))), TextButton(onPressed: () => Navigator.pop(dc, true), child: Text(app.tr('Submit', 'அனுப்பு')))],
        ),
      ),
    );
    if (ok != true) return;
    try {
      final t = cm.text.trim();
      await BusApi.post('/food/orders/${o['orderId']}/rate', <String, dynamic>{'stars': stars, if (t.isNotEmpty) 'comment': t});
      if (mounted) _msg(app.tr('Thanks for rating!', 'மதிப்பீட்டுக்கு நன்றி!'));
      _load(silent: true);
    } catch (e) {
      if (mounted) _msg(BusApi.friendly(e));
    }
  }
}

// ======================= bill sheet =======================
Future<void> showFoodBillSheet(BuildContext context, int orderId) async {
  Map<String, dynamic>? o;
  var items = <Map<String, dynamic>>[];
  String? err;
  try {
    final r = await BusApi.get('/food/orders/$orderId') as Map<String, dynamic>;
    o = r['order'] is Map ? Map<String, dynamic>.from(r['order'] as Map) : null;
    items = _rows(r['items']);
  } catch (e) {
    err = BusApi.friendly(e);
  }
  if (!context.mounted) return;
  if (o == null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? 'Could not load the bill.')));
    return;
  }
  final od = o;
  final pickup = _s(od['fulfilType']) == 'Pickup';
  Widget row(String l, String v, {bool bold = false, Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [Expanded(child: Text(l, style: ts(bold ? 15 : 12.5, weight: bold ? FontWeight.w800 : FontWeight.w500, color: bold ? kInk : const Color(0xFF475569)))), Text(v, style: ts(bold ? 16 : 12.5, weight: FontWeight.w800, color: color ?? (bold ? kBrand : const Color(0xFF1E293B))))]),
      );
  final fees = _n(od['packingCharge']) + _n(od['platformFee']);
  final fee = _n(od['deliveryFee']);
  final ref = _s(od['paymentRef']);
  final method = _s(od['paymentMethod']);
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (c) => foodScale(
      c,
      Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.9),
        padding: EdgeInsets.fromLTRB(20, 12, 20, 16 + MediaQuery.of(c).padding.bottom),
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(color: const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(4))),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), decoration: BoxDecoration(color: const Color(0xFFE0F2FE), borderRadius: BorderRadius.circular(20)), child: Text('${pickup ? app.tr('PICKUP', 'பிக்கப்') : app.tr('DELIVERY', 'டெலிவரி')} • #${_s(od['orderNo'])}', style: ts(10, weight: FontWeight.w800, color: kBrandDark))),
                const SizedBox(height: 4),
                Text(_hotelName(od), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(16, weight: FontWeight.w800)),
                Text('${_day(od['placedAt'])} • Aruppukottai', style: ts(11, color: kMuted)),
              ]),
            ),
            GestureDetector(onTap: () => Navigator.pop(c), child: Container(width: 36, height: 36, decoration: const BoxDecoration(color: Color(0xFFF1F5F9), shape: BoxShape.circle), child: const Icon(Icons.close_rounded, size: 18))),
          ]),
          const Divider(height: 22, color: Color(0xFFE0F2FE)),
          Flexible(
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(app.tr('ITEMIZED FOOD BILL', 'உணவு பில் விவரம்'), style: ts(10.5, weight: FontWeight.w800, color: const Color(0xFF94A3B8))),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: _kSkyBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE0F2FE))),
                  child: Column(children: [
                    for (final i in items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${_s(i['nameEn'])}${_s(i['variantName']).isNotEmpty ? ' (${_s(i['variantName'])})' : ''} (x${_s(i['qty'])})', style: ts(12.5, weight: FontWeight.w700)),
                              if ([_s(i['spiceLevel']), _s(i['addOnsText']), _s(i['itemNote'])].any((x) => x.isNotEmpty)) Text([for (final x in [_s(i['spiceLevel']), _s(i['addOnsText']), _s(i['itemNote'])]) if (x.isNotEmpty) x].join(' • '), style: ts(10.5, color: kMuted)),
                            ]),
                          ),
                          Text(rupee(_n(i['lineTotal'])), style: ts(12.5, weight: FontWeight.w800)),
                        ]),
                      ),
                  ]),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE2E8F0))),
                  child: Column(children: [
                    row(app.tr('Item Total', 'பொருட்கள் மொத்தம்'), rupee(_n(od['itemsTotal']))),
                    if (fees > 0) row(app.tr('Packing & Platform fee', 'பேக்கிங் & தளக் கட்டணம்'), rupee(fees)),
                    row(pickup ? app.tr('Pickup Fee', 'பிக்கப் கட்டணம்') : app.tr('Delivery Fee', 'டெலிவரி கட்டணம்'), fee <= 0 ? app.tr('FREE', 'இலவசம்') : rupee(fee), color: fee <= 0 ? kGreen : null),
                    if (_n(od['tipAmount']) > 0) row(app.tr('Tip', 'டிப்'), rupee(_n(od['tipAmount']))),
                    if (_n(od['discountAmount']) > 0) row('${app.tr('Offer', 'சலுகை')} ${_s(od['couponCode'])}', '-${rupee(_n(od['discountAmount']))}', color: kGreen),
                    const Divider(height: 14, color: Color(0xFFE2E8F0)),
                    row(app.tr('Grand Total', 'மொத்தம்'), rupee(_n(od['totalAmount'])), bold: true),
                  ]),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(color: const Color(0xFFE0F2FE).withOpacity(0.6), borderRadius: BorderRadius.circular(16), border: Border.all(color: kBrandMid)),
                  child: Row(children: [
                    Expanded(child: Text(method == 'COD' ? app.tr('Payment', 'பணம் செலுத்தல்') : app.tr('Payment Ref ID', 'பேமென்ட் Ref ID'), style: ts(12, weight: FontWeight.w600, color: const Color(0xFF475569)))),
                    Flexible(child: Text(method == 'COD' ? app.tr('Cash', 'பணம்') : (ref.isEmpty ? _s(od['paymentStatus']) : ref), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, weight: FontWeight.w800, color: kBrandDark))),
                  ]),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: GestureDetector(
                onTap: () {
                  Navigator.pop(c);
                  reorderFood(context, orderId);
                },
                child: Container(padding: const EdgeInsets.symmetric(vertical: 13), decoration: BoxDecoration(color: kBrand, borderRadius: BorderRadius.circular(16)), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.replay_rounded, size: 15, color: Colors.white), const SizedBox(width: 6), Text(app.tr('Re-Order', 'மீண்டும் ஆர்டர்'), style: ts(13, weight: FontWeight.w800, color: Colors.white))])),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: GestureDetector(onTap: () => Navigator.pop(c), child: Container(padding: const EdgeInsets.symmetric(vertical: 13), alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(16)), child: Text(app.tr('Close', 'மூடு'), style: ts(13, weight: FontWeight.w800))))),
          ]),
        ]),
      ),
    ),
  );
}

// ======================= pickup pass =======================
Future<void> showPickupPass(BuildContext context, int orderId) async {
  Map<String, dynamic>? o;
  try {
    final r = await BusApi.get('/food/orders/$orderId') as Map<String, dynamic>;
    o = r['order'] is Map ? Map<String, dynamic>.from(r['order'] as Map) : null;
  } catch (_) {}
  if (!context.mounted || o == null) return;
  final od = o;
  final token = _s(od['pickupToken']);
  final ready = _s(od['status']) == 'Ready';
  final hn = _hotelName(od);
  final addr = app.lang == 'ta' && _s(od['hotelAddressTa']).isNotEmpty ? _s(od['hotelAddressTa']) : _s(od['hotelAddressEn']);
  await showDialog<void>(
    context: context,
    builder: (c) => foodScale(
      c,
      Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(20),
        child: Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26), border: Border.all(color: kBrandMid, width: 2)),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF1A73E8), Color(0xFF1557B0)])),
                child: Column(children: [
                  Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(20)), child: Text('I ❤️ APK • ${app.tr('PICKUP COUNTER PASS', 'பிக்கப் கவுண்டர் பாஸ்')}', style: ts(9.5, weight: FontWeight.w800, color: Colors.white))),
                  const SizedBox(height: 8),
                  Text(hn, textAlign: TextAlign.center, style: ts(19, weight: FontWeight.w800, color: Colors.white)),
                  if (addr.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(addr, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(11.5, color: const Color(0xFFD2E3FC)))),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                    decoration: BoxDecoration(color: _kSkyBg, borderRadius: BorderRadius.circular(18), border: Border.all(color: kBrand.withOpacity(0.5), width: 2)),
                    child: Column(children: [
                      Text(app.tr('PICKUP TOKEN NUMBER', 'பிக்கப் டோக்கன் எண்'), style: ts(10.5, weight: FontWeight.w800, color: kBrandDark)),
                      const SizedBox(height: 4),
                      Text(token.isEmpty ? '--' : '#$token', style: ts(36, weight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5), decoration: BoxDecoration(color: ready ? const Color(0xFFD1FAE5) : const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(20)), child: Text(ready ? '✓ ${app.tr('Ready at Counter', 'கவுண்டரில் தயார்')}' : app.tr('Being prepared', 'தயாராகிறது'), style: ts(11.5, weight: FontWeight.w800, color: ready ? const Color(0xFF065F46) : const Color(0xFF92400E)))),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE2E8F0))),
                    child: Row(children: [
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('#${_s(od['orderNo'])}', style: ts(13.5, weight: FontWeight.w800)), const SizedBox(height: 3), Text(_s(od['pickupSlot']).isEmpty ? app.tr('Pickup', 'பிக்கப்') : _s(od['pickupSlot']), style: ts(12, weight: FontWeight.w700, color: kBrand)), const SizedBox(height: 3), Text('${rupee(_n(od['totalAmount']))} • ${_s(od['paymentMethod']) == 'COD' ? app.tr('Pay at counter', 'கவுண்டரில் செலுத்தவும்') : app.tr('Paid', 'செலுத்தப்பட்டது')}', style: ts(11, weight: FontWeight.w800, color: const Color(0xFF047857)))])),
                      Container(width: 78, height: 78, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kInk, width: 2)), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.qr_code_2_rounded, size: 42), Text('APK-${_s(od['orderNo'])}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(7.5, weight: FontWeight.w800))])),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9), decoration: BoxDecoration(color: const Color(0xFFFFFBEB), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFFDE68A))), child: Text('🛎️ ${app.tr('Show this pass at the hotel counter', 'இந்த பாஸை ஹோட்டல் கவுண்டரில் காட்டவும்')}', style: ts(12, weight: FontWeight.w700, color: const Color(0xFF78350F)))),
                  const SizedBox(height: 14),
                  GestureDetector(onTap: () => Navigator.pop(c), child: Container(width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 13), alignment: Alignment.center, decoration: BoxDecoration(color: kBrand, borderRadius: BorderRadius.circular(16)), child: Text(app.tr('Done', 'சரி'), style: ts(13.5, weight: FontWeight.w800, color: Colors.white)))),
                ]),
              ),
            ]),
          ),
        ),
      ),
    ),
  );
}

// ======================= re-order =======================
/// Puts the same dishes of an old order into the bag again (current prices) and opens the bag.
Future<void> reorderFood(BuildContext context, int orderId) async {
  final messenger = ScaffoldMessenger.of(context);
  void msg(String m) => messenger.showSnackBar(SnackBar(behavior: SnackBarBehavior.floating, content: Text(m)));
  try {
    final r = await BusApi.get('/food/orders/$orderId') as Map<String, dynamic>;
    final o = r['order'] as Map<String, dynamic>;
    final items = _rows(r['items']);
    final menu = await food.loadMenu((o['hotelId'] as num).toInt());
    var added = 0, skipped = 0;
    for (final it in items) {
      FoodItem? item;
      for (final x in menu.items) {
        if (x.id == (it['itemId'] as num?)?.toInt()) item = x;
      }
      if (item == null || !item.available) {
        skipped++;
        continue;
      }
      FoodVariant? variant;
      final vn = _s(it['variantName']);
      if (item.variants.isNotEmpty) {
        for (final v in item.variants) {
          if (v.available && (v.nameEn == vn || vn.isEmpty)) {
            variant = v;
            break;
          }
        }
        variant ??= item.variants.firstWhere((v) => v.available, orElse: () => item!.variants.first);
      }
      FoodSpice? spice;
      final sp = _s(it['spiceLevel']);
      if (sp.isNotEmpty) {
        for (final s in menu.spiceLevels) {
          if (s.nameEn == sp) spice = s;
        }
      }
      final wanted = _s(it['addOnsText']).split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      final ao = [for (final a in item.addOns) if (wanted.contains(a.nameEn)) a];
      cart.add(menu.hotel, item, variant, spice: spice, addOns: ao, note: _s(it['itemNote']), qty: (it['qty'] as num?)?.toInt() ?? 1);
      added++;
    }
    if (added == 0) {
      msg(app.tr('These dishes are not available now.', 'இந்த உணவுகள் இப்போது கிடைக்கவில்லை.'));
      return;
    }
    if (skipped > 0) msg(app.tr('$skipped item(s) are not available now and were left out.', '$skipped பொருள் இப்போது கிடைக்கவில்லை, விடப்பட்டது.'));
    if (context.mounted) Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const CartScreen()));
  } catch (e) {
    msg(BusApi.friendly(e));
  }
}
