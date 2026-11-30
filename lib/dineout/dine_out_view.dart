import 'package:flutter/material.dart';

import '../app_state.dart';
import '../auth/auth_guard.dart';
import '../auth/auth_service.dart';
import '../bus/bus_api.dart';
import '../food/food_widgets.dart' show NetImg;
import '../theme.dart';
import 'dine_common.dart';
import 'dine_sheets.dart';

const Color _kSky = Color(0xFFF0F9FF);

/// The "Dine-Out" tab of Food & Hotels: partner hotels, book a table (with zero-wait pre-order), pay the hotel bill with the instant discount.
class DineOutView extends StatefulWidget {
  final VoidCallback onBack;
  const DineOutView({super.key, required this.onBack});

  @override
  State<DineOutView> createState() => _DineOutViewState();
}

class _DineOutViewState extends State<DineOutView> {
  List<Map<String, dynamic>> _hotels = [];
  List<Map<String, dynamic>> _dishes = [];
  List<Map<String, dynamic>> _bookings = [];
  List<Map<String, dynamic>> _bills = [];
  Map<String, String> _settings = {};
  bool _loading = true;
  String? _err;
  String _filter = 'all';
  final TextEditingController _q = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final c = await BusApi.get('/dine/config') as Map<String, dynamic>;
      final h = await BusApi.get('/dine/hotels') as Map<String, dynamic>;
      final st = <String, String>{};
      final raw = c['settings'];
      if (raw is Map) raw.forEach((k, v) => st['$k'] = '$v');
      if (!mounted) return;
      setState(() {
        _settings = st;
        _hotels = drows(h['hotels']);
        _dishes = drows(h['dishes']);
        _loading = false;
        _err = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _err = dineErr(e);
        });
      }
      return;
    }
    _loadMine();
  }

  Future<void> _loadMine() async {
    if (!auth.loggedIn) return;
    try {
      final b = drows(await BusApi.get('/dine/bookings'));
      final r = drows(await BusApi.get('/dine/bills'));
      if (mounted) {
        setState(() {
          _bookings = b;
          _bills = r;
        });
      }
    } catch (_) {}
  }

  List<Map<String, dynamic>> get _shown {
    final q = _q.text.trim().toLowerCase();
    return _hotels.where((h) {
      if (_filter == 'billoffer') {
        if (dn(h['discountPct']) <= 0) return false;
      } else if (_filter != 'all') {
        if (!ds(h['tags']).split(',').map((e) => e.trim()).contains(_filter)) return false;
      }
      if (q.isEmpty) return true;
      return '${ds(h['nameEn'])} ${ds(h['nameTa'])} ${ds(h['cuisineEn'])} ${ds(h['area'])} ${ds(h['facilities'])}'.toLowerCase().contains(q);
    }).toList();
  }

  Map<String, dynamic>? get _active {
    for (final b in _bookings) {
      if (b['isUpcoming'] == true) return b;
    }
    return null;
  }

  Map<String, dynamic>? _hotel(dynamic id) {
    for (final h in _hotels) {
      if (ds(h['hotelId']) == ds(id)) return h;
    }
    return null;
  }

  String _pct(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  // ---------- actions ----------
  Future<void> _book(Map<String, dynamic> h) async {
    if (h['acceptsBooking'] == false) {
      dineMsg(context, app.tr('This hotel is not taking table bookings now.', 'இந்த ஹோட்டல் இப்போது டேபிள் பதிவு எடுக்கவில்லை.'));
      return;
    }
    final dishes = [for (final d in _dishes) if (ds(d['hotelId']) == ds(h['hotelId'])) d];
    final b = await showDineBookSheet(context, h, dishes, _settings);
    if (b == null || !mounted) return;
    _loadMine();
    await _pass(b, h);
  }

  Future<void> _pass(Map<String, dynamic> b, Map<String, dynamic>? h, {bool canCancel = true}) async {
    final pct = h == null ? 0.0 : dn(h['discountPct']);
    final r = await showDinePass(context, b, discountText: pct > 0 ? app.tr('Pay Hotel Bill (${_pct(pct)}% OFF)', 'பில் செலுத்து (${_pct(pct)}% சலுகை)') : null, canCancel: canCancel);
    if (!mounted) return;
    if (r == 'pay') {
      await _pay(h == null ? null : (h['hotelId'] as num).toInt(), bookingId: (b['bookingId'] as num?)?.toInt());
    } else {
      _loadMine();
    }
  }

  Future<void> _pay(int? hotelId, {int? bookingId}) async {
    if (!await requireLogin(context, whyEn: 'Please login to pay the bill.', whyTa: 'பில் செலுத்த உள்நுழையவும்.')) return;
    if (!mounted) return;
    final bill = await showDinePaySheet(context, _hotels, hotelId, _settings, bookingId: bookingId);
    if (bill == null || !mounted) return;
    _loadMine();
    if (bill.isNotEmpty) await showDineReceipt(context, bill);
  }

  // ---------- build ----------
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([app, auth]),
      builder: (c, _) {
        final pad = MediaQuery.of(context).padding.top;
        final list = _shown;
        return Column(children: [
          Container(
            padding: EdgeInsets.fromLTRB(16, pad + 8, 16, 12),
            decoration: BoxDecoration(color: kTint, border: Border(bottom: BorderSide(color: kBrandMid.withAlpha(90)))),
            child: Column(children: [
              Row(children: [
                GestureDetector(
                  onTap: widget.onBack,
                  child: Container(width: 36, height: 36, decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: kBrandMid.withAlpha(120)), boxShadow: kSoftShadow), child: const Icon(Icons.arrow_back_rounded, size: 18, color: kBrand)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(app.tr('Aruppukottai — Dine-Out', 'அருப்புக்கோட்டை — டைன்-அவுட்'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, weight: FontWeight.w800)),
                    Text(app.tr('Book tables & save on hotel bills', 'டேபிள் பதிவு & ஹோட்டல் பில்லில் சேமிப்பு'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(11, color: kMuted)),
                  ]),
                ),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBrandMid.withAlpha(140))),
                    child: Row(children: [
                      const Icon(Icons.search_rounded, size: 17, color: kBrand),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _q,
                          onChanged: (_) => setState(() {}),
                          style: ts(12.5),
                          decoration: InputDecoration(border: InputBorder.none, isDense: true, contentPadding: const EdgeInsets.symmetric(vertical: 11), hintText: app.tr('Search AC family hall, biriyani, night parotta...', 'AC ஹால், பிரியாணி, பரோட்டா தேடுங்கள்...'), hintStyle: ts(12, color: kMuted)),
                        ),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => _pay(null),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBrandMid.withAlpha(140))),
                    child: Row(children: [const Icon(Icons.qr_code_2_rounded, size: 16, color: kBrandDark), const SizedBox(width: 5), Text(app.tr('Pay Bill', 'பில்'), style: ts(11.5, weight: FontWeight.w800, color: kBrandDark))]),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              SizedBox(
                height: 32,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  _chip('all', app.tr('All Dine-In', 'அனைத்தும்')),
                  _chip('ac', app.tr('❄️ AC Family Hall', '❄️ AC குடும்ப ஹால்')),
                  _chip('billoffer', app.tr('💸 Bill Pay Offers', '💸 பில் சலுகை')),
                  _chip('parking', app.tr('🅿️ Parking', '🅿️ பார்க்கிங்')),
                  _chip('party', app.tr('🎉 Party Hall', '🎉 பார்ட்டி ஹால்')),
                ]),
              ),
            ]),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 30), children: [
                _offerBanner(),
                if (_active != null) ...[const SizedBox(height: 14), _activeBanner(_active!)],
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(app.tr('Dine-In Hotels in Aruppukottai', 'அருப்புக்கோட்டை டைன்-இன் ஹோட்டல்கள்'), style: ts(15, weight: FontWeight.w800)),
                      Text(app.tr('Reserve AC tables, pre-order dishes or pay bill with discount', 'AC டேபிள் பதிவு, முன்பே ஆர்டர் அல்லது தள்ளுபடியில் பில்'), style: ts(11, color: kMuted)),
                    ]),
                  ),
                  Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: kBrandMid.withAlpha(140))), child: Text('${list.length} ${app.tr(list.length == 1 ? 'Hotel' : 'Hotels', 'ஹோட்டல்')}', style: ts(11, weight: FontWeight.w800, color: kBrandDark))),
                ]),
                const SizedBox(height: 12),
                if (_loading)
                  const Padding(padding: EdgeInsets.only(top: 50), child: Center(child: CircularProgressIndicator()))
                else if (_err != null && _hotels.isEmpty)
                  Padding(padding: const EdgeInsets.only(top: 40), child: Center(child: Text(_err!, textAlign: TextAlign.center, style: ts(12.5, color: kRed))))
                else if (list.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(26),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: kBrandMid.withAlpha(140))),
                    child: Column(children: [
                      Text(_hotels.isEmpty ? app.tr('No Dine-Out hotels yet.', 'டைன்-அவுட் ஹோட்டல்கள் இன்னும் இல்லை.') : app.tr('No matching hotels found', 'பொருந்தும் ஹோட்டல்கள் இல்லை'), style: ts(13, weight: FontWeight.w800)),
                      if (_hotels.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        GestureDetector(
                          onTap: () => setState(() {
                            _filter = 'all';
                            _q.clear();
                          }),
                          child: Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9), decoration: BoxDecoration(color: kBrand, borderRadius: BorderRadius.circular(12)), child: Text(app.tr('Show All Hotels', 'அனைத்தையும் காட்டு'), style: ts(12, weight: FontWeight.w800, color: Colors.white))),
                        ),
                      ],
                    ]),
                  )
                else
                  for (final h in list) Padding(padding: const EdgeInsets.only(bottom: 16), child: _hotelCard(h)),
                if (_bills.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(app.tr('My Receipts', 'என் ரசீதுகள்'), style: ts(15, weight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  for (final b in _bills.take(5)) _billTile(b),
                ],
              ]),
            ),
          ),
        ]);
      },
    );
  }

  Widget _chip(String id, String label) {
    final on = _filter == id;
    return GestureDetector(
      onTap: () => setState(() => _filter = id),
      child: Container(
        margin: const EdgeInsets.only(right: 7),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
        decoration: BoxDecoration(color: on ? kBrand : Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: on ? kBrand : kBrandMid.withAlpha(140))),
        child: Text(label, style: ts(11.5, weight: on ? FontWeight.w800 : FontWeight.w700, color: on ? Colors.white : kInk)),
      ),
    );
  }

  Widget _offerBanner() {
    double best = 0;
    for (final h in _hotels) {
      if (dn(h['discountPct']) > best) best = dn(h['discountPct']);
    }
    final pct = best > 0 ? _pct(best) : ds(_settings['Dine.DefaultDiscountPct']).isEmpty ? '10' : ds(_settings['Dine.DefaultDiscountPct']);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1A73E8), Color(0xFF1557B0), Color(0xFF0E3F85)]), borderRadius: BorderRadius.circular(24), boxShadow: const [BoxShadow(color: Color(0x331A73E8), blurRadius: 18, offset: Offset(0, 8))]),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(20)), child: Text('✨ I ❤️ APK ${app.tr('DINE-OUT PAY', 'டைன்-அவுட் பே')}', style: ts(9.5, weight: FontWeight.w800, color: Colors.white))),
            const SizedBox(height: 7),
            Text(app.tr('Flat $pct% OFF on Hotel Bills', 'ஹோட்டல் பில்லில் $pct% தள்ளுபடி'), style: ts(17, weight: FontWeight.w800, color: Colors.white, height: 1.2)),
            const SizedBox(height: 4),
            Text(app.tr('Dine at partner hotels in Aruppukottai & pay your bill directly via I ❤️ APK Pay for instant savings!', 'கூட்டு ஹோட்டல்களில் சாப்பிட்டு I ❤️ APK வழியாக பில் செலுத்தி உடனடி சேமிப்பு!'), style: ts(11, color: const Color(0xFFD2E3FC), height: 1.4)),
            const SizedBox(height: 11),
            GestureDetector(
              onTap: () => _pay(null),
              child: Container(padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13)), child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.receipt_long_rounded, size: 15, color: kBrand), const SizedBox(width: 6), Text(app.tr('Pay Hotel Bill', 'ஹோட்டல் பில் செலுத்து'), style: ts(12, weight: FontWeight.w800, color: kBrandDark))])),
            ),
          ]),
        ),
        const SizedBox(width: 12),
        Container(
          width: 78,
          height: 94,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
          child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Container(width: 30, height: 30, decoration: const BoxDecoration(color: Color(0xFFE0F2FE), shape: BoxShape.circle), child: const Icon(Icons.restaurant_rounded, size: 14, color: kBrand)),
            Column(children: [Text('$pct%', style: ts(15, weight: FontWeight.w800, color: kBrand)), Text(app.tr('INSTANT OFF', 'உடனடி'), style: ts(8, weight: FontWeight.w800, color: kMuted))]),
            Container(width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 2), decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(5)), child: Text(app.tr('NO LIMIT', 'வரம்பு இல்லை'), textAlign: TextAlign.center, style: ts(7.5, weight: FontWeight.w800, color: const Color(0xFF047857)))),
          ]),
        ),
      ]),
    );
  }

  Widget _activeBanner(Map<String, dynamic> b) {
    final h = _hotel(b['hotelId']);
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0xFFA7F3D0)), boxShadow: kSoftShadow),
      child: Row(children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(color: const Color(0xFF059669), borderRadius: BorderRadius.circular(15)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text(app.tr('TOKEN', 'டோக்கன்'), style: ts(7.5, weight: FontWeight.w800, color: Colors.white)), Text('#${ds(b['bookingNo'])}', style: ts(10, weight: FontWeight.w800, color: Colors.white))]),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(app.tr('CONFIRMED TABLE BOOKING', 'உறுதியான டேபிள் பதிவு'), style: ts(9.5, weight: FontWeight.w800, color: const Color(0xFF047857))),
            Text(dineHotelName(b), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, weight: FontWeight.w800)),
            Text('${dineSeating(ds(b['seating']))} • ${dineDay(ds(b['bookDate']))}, ${dineTime(ds(b['slotTime']))}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(10.5, color: kMuted)),
          ]),
        ),
        GestureDetector(
          onTap: () => _pass(b, h),
          child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFA7F3D0))), child: Text(app.tr('Show Pass', 'பாஸ்'), style: ts(10.5, weight: FontWeight.w800, color: const Color(0xFF047857)))),
        ),
      ]),
    );
  }

  Widget _hotelCard(Map<String, dynamic> h) {
    final pic = ds(h['pictureFile']);
    final facs = ds(h['facilities']).split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    final pct = dn(h['discountPct']);
    final badge = ds(h['offerBadge']).isNotEmpty ? ds(h['offerBadge']) : (pct > 0 ? app.tr('Flat ${_pct(pct)}% OFF Bill', '${_pct(pct)}% பில் தள்ளுபடி') : '');
    final cuisine = app.lang == 'ta' && ds(h['cuisineTa']).isNotEmpty ? ds(h['cuisineTa']) : ds(h['cuisineEn']);
    final rating = dn(h['ratingAvg']);
    final two = dn(h['priceForTwo']);
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: kBrandMid.withAlpha(140)), boxShadow: kSoftShadow),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        GestureDetector(
          onTap: () => _book(h),
          child: SizedBox(
            height: 168,
            child: Stack(fit: StackFit.expand, children: [
              Container(color: kTint, child: const Icon(Icons.restaurant_rounded, size: 40, color: kBrandMid)),
              if (pic.isNotEmpty) NetImg(file: pic, cacheWidth: 800),
              const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0x00000000), Color(0xE6020617)], stops: [0, 0.35, 1]))),
              Positioned(
                top: 10,
                left: 10,
                right: 10,
                child: Row(children: [
                  Flexible(child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: Colors.white.withOpacity(0.95), borderRadius: BorderRadius.circular(20)), child: Text('📍 ${ds(h['area'])}', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(10, weight: FontWeight.w800, color: kBrandDark)))),
                  const Spacer(),
                  if (rating > 0) Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: const Color(0xFF059669), borderRadius: BorderRadius.circular(20)), child: Text('${rating.toStringAsFixed(1)} ★', style: ts(11, weight: FontWeight.w800, color: Colors.white))),
                ]),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 10,
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (badge.isNotEmpty) Container(margin: const EdgeInsets.only(bottom: 4), padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2), decoration: BoxDecoration(color: kBrand, borderRadius: BorderRadius.circular(7)), child: Text('💸 $badge', style: ts(10, weight: FontWeight.w800, color: Colors.white))),
                      Text(dineName(h), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(16, weight: FontWeight.w800, color: Colors.white)),
                    ]),
                  ),
                  if (two > 0) ...[const SizedBox(width: 8), Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(11)), child: Text('₹${two.toStringAsFixed(0)} ${app.tr('for two', 'இருவருக்கு')}', style: ts(11, weight: FontWeight.w800)))],
                ]),
              ),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (cuisine.isNotEmpty) Text(cuisine, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, weight: FontWeight.w600, color: const Color(0xFF475569))),
            if (facs.isNotEmpty) ...[
              const SizedBox(height: 9),
              Wrap(spacing: 6, runSpacing: 6, children: [for (final f in facs) Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: _kSky, borderRadius: BorderRadius.circular(11), border: Border.all(color: kBrandMid.withAlpha(110))), child: Text(f, style: ts(10, weight: FontWeight.w700, color: kBrandDark)))]),
            ],
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                flex: 3,
                child: GestureDetector(
                  onTap: () => _book(h),
                  child: Container(padding: const EdgeInsets.symmetric(vertical: 11), decoration: BoxDecoration(color: kBrand, borderRadius: BorderRadius.circular(13)), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.event_available_rounded, size: 14, color: Colors.white), const SizedBox(width: 6), Flexible(child: Text(app.tr('Book a Table', 'டேபிள் பதிவு'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, weight: FontWeight.w800, color: Colors.white)))])),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: GestureDetector(
                  onTap: () {
                    if (h['acceptsBillPay'] == false) {
                      dineMsg(context, app.tr('This hotel is not taking bill payments now.', 'இந்த ஹோட்டல் இப்போது பில் பேமென்ட் எடுக்கவில்லை.'));
                      return;
                    }
                    _pay((h['hotelId'] as num).toInt());
                  },
                  child: Container(padding: const EdgeInsets.symmetric(vertical: 11), decoration: BoxDecoration(color: _kSky, borderRadius: BorderRadius.circular(13), border: Border.all(color: kBrandMid.withAlpha(140))), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.percent_rounded, size: 13, color: kBrandDark), const SizedBox(width: 4), Flexible(child: Text(app.tr('Pay Bill', 'பில்'), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12, weight: FontWeight.w800, color: kBrandDark)))])),
                ),
              ),
            ]),
          ]),
        ),
      ]),
    );
  }

  Widget _billTile(Map<String, dynamic> b) {
    final net = dn(b['netAmount']);
    final refunded = ds(b['status']) == 'Refunded';
    return GestureDetector(
      onTap: () => showDineReceipt(context, b),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBrandMid.withAlpha(120))),
        child: Row(children: [
          const Icon(Icons.receipt_long_rounded, size: 20, color: kBrand),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(dineHotelName(b), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, weight: FontWeight.w800)), Text('#${ds(b['receiptNo'])} • ${ds(b['paidAt']).length >= 10 ? ds(b['paidAt']).substring(0, 10) : ''}', style: ts(10.5, color: kMuted))])),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('₹${net == net.roundToDouble() ? net.toStringAsFixed(0) : net.toStringAsFixed(2)}', style: ts(13, weight: FontWeight.w800, color: refunded ? kMuted : kGreen)),
            if (refunded) Text(app.tr('Refunded', 'திரும்பப்பெற்றது'), style: ts(9.5, weight: FontWeight.w700, color: kRed)),
          ]),
        ]),
      ),
    );
  }
}
