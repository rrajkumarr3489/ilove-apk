import 'dart:async';

import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../app_state.dart';
import '../auth/auth_guard.dart';
import '../auth/auth_service.dart';
import '../bus/bus_api.dart';
import '../food/food_widgets.dart' show foodScale;
import '../theme.dart';
import 'dine_common.dart';

const Color _kSky = Color(0xFFF0F9FF);
const Color _kEmerald = Color(0xFF059669);

BoxDecoration _sheetDeco() => const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28)));

Widget _grab() => Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: const Color(0xFFCBD5E1), borderRadius: BorderRadius.circular(4))));

Widget _closeBtn(BuildContext c) => GestureDetector(
      onTap: () => Navigator.pop(c),
      child: Container(width: 34, height: 34, decoration: const BoxDecoration(color: Color(0xFFF1F5F9), shape: BoxShape.circle), child: const Icon(Icons.close_rounded, size: 17)),
    );

Widget _bigBtn(String label, IconData? icon, VoidCallback? f, {Color color = kBrand, Color fg = Colors.white, bool busy = false}) => GestureDetector(
      onTap: busy ? null : f,
      child: Container(
        height: 50,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: f == null ? const Color(0xFFCBD5E1) : color, borderRadius: BorderRadius.circular(16)),
        child: busy
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
            : Row(mainAxisAlignment: MainAxisAlignment.center, children: [if (icon != null) ...[Icon(icon, size: 16, color: fg), const SizedBox(width: 8)], Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13.5, weight: FontWeight.w800, color: fg)))]),
      ),
    );

// ============================ 1. BOOK A TABLE ============================
/// Returns the booking the server made (or null when closed). The caller shows the pass.
Future<Map<String, dynamic>?> showDineBookSheet(BuildContext context, Map<String, dynamic> hotel, List<Map<String, dynamic>> dishes, Map<String, String> settings) {
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (c) => foodScale(c, _BookSheet(hotel: hotel, dishes: dishes, settings: settings)),
  );
}

class _BookSheet extends StatefulWidget {
  final Map<String, dynamic> hotel;
  final List<Map<String, dynamic>> dishes;
  final Map<String, String> settings;
  const _BookSheet({required this.hotel, required this.dishes, required this.settings});

  @override
  State<_BookSheet> createState() => _BookSheetState();
}

class _BookSheetState extends State<_BookSheet> {
  late List<String> _seatings;
  String _seating = '';
  int _dayIx = 0;
  String _slot = '';
  List<Map<String, dynamic>> _slots = [];
  bool _slotsLoading = true;
  String? _slotErr;
  bool _pre = false;
  final Set<String> _picked = {};
  final TextEditingController _name = TextEditingController();
  bool _busy = false;
  int _req = 0;

  Map<String, dynamic> get h => widget.hotel;
  int get _days => (int.tryParse(ds(h['bookDaysAhead'])) ?? 1).clamp(0, 6);

  @override
  void initState() {
    super.initState();
    final raw = widget.settings['Dine.Seatings'] ?? '2 Members,4 Members,6 Members,8+ Group,AC Family Hall';
    _seatings = raw.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    _seating = _seatings.contains('4 Members') ? '4 Members' : (_seatings.isEmpty ? '' : _seatings.first);
    _loadSlots();
  }

  DateTime _date(int ix) {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day).add(Duration(days: ix));
  }

  Future<void> _loadSlots() async {
    final my = ++_req;
    setState(() {
      _slotsLoading = true;
      _slotErr = null;
    });
    try {
      final r = drows(await BusApi.get('/dine/slots', query: {'hotelId': ds(h['hotelId']), 'date': dineIso(_date(_dayIx))}));
      if (!mounted || my != _req) return;
      setState(() {
        _slots = r;
        _slotsLoading = false;
        final ok = r.any((s) => ds(s['slotTime']) == _slot && _free(s));
        if (!ok) _slot = '';
      });
    } catch (e) {
      if (mounted && my == _req) {
        setState(() {
          _slotsLoading = false;
          _slotErr = dineErr(e);
        });
      }
    }
  }

  bool _free(Map<String, dynamic> s) => s['isPast'] != true && dn(s['booked']) < dn(s['capacity']);

  Future<void> _confirm() async {
    if (_slot.isEmpty) {
      dineMsg(context, app.tr('Please choose a time slot.', 'நேரத்தை தேர்வு செய்யவும்.'));
      return;
    }
    if (!await requireLogin(context, whyEn: 'Please login to book a table.', whyTa: 'டேபிள் பதிவு செய்ய உள்நுழையவும்.')) return;
    setState(() => _busy = true);
    try {
      final name = _name.text.trim();
      final r = await BusApi.post('/dine/book', <String, dynamic>{
        'hotelId': h['hotelId'],
        'date': dineIso(_date(_dayIx)),
        'slot': _slot,
        'seating': _seating,
        'guests': dineGuests(_seating),
        if (name.isNotEmpty) 'guestName': name,
        if (_pre && _picked.isNotEmpty) 'preOrder': _picked.toList(),
      });
      if (!mounted) return;
      final b = r is Map && r['booking'] is Map ? Map<String, dynamic>.from(r['booking'] as Map) : <String, dynamic>{};
      Navigator.pop(context, b);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        dineMsg(context, dineErr(e));
        _loadSlots();
      }
    }
  }

  Widget _chip(String label, bool on, VoidCallback? f, {bool wide = false, bool dim = false}) => GestureDetector(
        onTap: f,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: on ? _kSky : (dim ? const Color(0xFFF1F5F9) : Colors.white), borderRadius: BorderRadius.circular(13), border: Border.all(color: on ? kBrand : kBrandMid.withOpacity(0.7), width: on ? 2 : 1)),
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: ts(11.5, weight: on ? FontWeight.w800 : FontWeight.w700, color: dim ? const Color(0xFF94A3B8) : (on ? kBrandDark : const Color(0xFF334155)))),
        ),
      );

  Widget _grid(List<Widget> kids, {int cols = 3}) => LayoutBuilder(
        builder: (c, bc) {
          final w = (bc.maxWidth - (cols - 1) * 8) / cols;
          return Wrap(spacing: 8, runSpacing: 8, children: [for (final k in kids) SizedBox(width: w, child: k)]);
        },
      );

  Widget _label(String t, {String? tag, Color tagColor = kBrandDark}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [Expanded(child: Text(t, style: ts(12.5, weight: FontWeight.w800))), if (tag != null) Text(tag, style: ts(10.5, weight: FontWeight.w800, color: tagColor))]),
      );

  @override
  Widget build(BuildContext context) {
    final dishes = [for (final d in widget.dishes) dineName(d)];
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
        padding: EdgeInsets.fromLTRB(20, 12, 20, 14 + MediaQuery.of(context).padding.bottom),
        decoration: _sheetDeco(),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _grab(),
          const SizedBox(height: 10),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(app.tr('RESERVE DINING TABLE', 'டேபிள் முன்பதிவு'), style: ts(10, weight: FontWeight.w800, color: kBrand)),
                Text(dineName(h), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(16, weight: FontWeight.w800)),
                Text(ds(h['area']), maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(11, color: kMuted)),
              ]),
            ),
            _closeBtn(context),
          ]),
          const Divider(height: 20, color: Color(0xFFE2E8F0)),
          Flexible(
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _label('1. ${app.tr('Select Guests / Seating', 'நபர்கள் / இருக்கை')}', tag: app.tr('Required', 'அவசியம்')),
                _grid([for (final s in _seatings) _chip(dineSeating(s), _seating == s, () => setState(() => _seating = s))]),
                const SizedBox(height: 16),
                _label('2. ${app.tr('Select Day', 'நாளை தேர்வு செய்')}'),
                _grid([for (var i = 0; i <= _days; i++) _chip('${i == 0 ? '📅' : '🗓️'} ${dineDay(dineIso(_date(i)))}', _dayIx == i, () {
                      setState(() => _dayIx = i);
                      _loadSlots();
                    })], cols: _days >= 2 ? 3 : 2),
                const SizedBox(height: 16),
                _label('3. ${app.tr('Choose Dining Time Slot', 'நேரத்தை தேர்வு செய்')}', tag: app.tr('Instant Confirmation', 'உடனடி உறுதி'), tagColor: _kEmerald),
                if (_slotsLoading)
                  const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))))
                else if (_slotErr != null)
                  Text(_slotErr!, style: ts(12, color: kRed))
                else if (_slots.isEmpty)
                  Text(app.tr('No slots for this day.', 'இந்த நாளுக்கு நேரம் இல்லை.'), style: ts(12, color: kMuted))
                else
                  _grid([
                    for (final s in _slots)
                      _chip(ds(s['isPast']) == 'true' ? dineTime(ds(s['slotTime'])) : (_free(s) ? dineTime(ds(s['slotTime'])) : '${dineTime(ds(s['slotTime']))} • ${app.tr('Full', 'நிரம்பியது')}'), _slot == ds(s['slotTime']), _free(s) ? () => setState(() => _slot = ds(s['slotTime'])) : null, dim: !_free(s)),
                  ]),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: _kSky, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBrandMid.withOpacity(0.7))),
                  child: Column(children: [
                    Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('⚡ ${app.tr('Pre-Order Food (Zero Wait)', 'முன்கூட்டியே உணவு (காத்திருப்பு இல்லை)')}', style: ts(12.5, weight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text(app.tr('Kitchen starts preparing 10 mins before you arrive', 'நீங்கள் வருவதற்கு 10 நிமிடம் முன் சமையல் தொடங்கும்'), style: ts(10.5, color: kMuted, height: 1.3)),
                        ]),
                      ),
                      Switch(value: _pre, activeColor: kBrand, onChanged: dishes.isEmpty ? null : (v) => setState(() => _pre = v)),
                    ]),
                    if (_pre && dishes.isNotEmpty) ...[
                      const Divider(height: 14),
                      _grid([
                        for (final d in dishes)
                          GestureDetector(
                            onTap: () => setState(() => _picked.contains(d) ? _picked.remove(d) : _picked.add(d)),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: _picked.contains(d) ? kBrand : kBrandMid.withOpacity(0.7))),
                              child: Row(children: [Icon(_picked.contains(d) ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, size: 17, color: kBrand), const SizedBox(width: 6), Expanded(child: Text(d, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(11, weight: FontWeight.w700)))]),
                            ),
                          ),
                      ], cols: 2),
                    ],
                  ]),
                ),
                const SizedBox(height: 16),
                Text(app.tr('Guest Name (Optional)', 'விருந்தினர் பெயர் (விருப்பம்)'), style: ts(12.5, weight: FontWeight.w800)),
                const SizedBox(height: 6),
                TextField(
                  controller: _name,
                  maxLength: 60,
                  style: ts(13),
                  decoration: InputDecoration(counterText: '', hintText: app.tr('e.g., Karthik & Family', 'எ.கா. கார்த்திக் & குடும்பம்'), filled: true, fillColor: _kSky, isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: kBrandMid.withOpacity(0.7)))),
                ),
                const SizedBox(height: 6),
              ]),
            ),
          ),
          const SizedBox(height: 10),
          _bigBtn(app.tr('Confirm Table Booking (Free)', 'டேபிள் முன்பதிவு உறுதி (இலவசம்)'), Icons.event_available_rounded, _slot.isEmpty ? null : _confirm, busy: _busy),
        ]),
      ),
    );
  }
}

// ============================ 2. TABLE PASS ============================
/// The green "Your table is confirmed" pass. Returns 'pay' when the customer taps Pay Hotel Bill, 'cancelled' after a cancel.
Future<String?> showDinePass(BuildContext context, Map<String, dynamic> b, {String? discountText, bool canCancel = false}) {
  return Navigator.push<String>(
    context,
    MaterialPageRoute<String>(fullscreenDialog: true, builder: (c) => foodScale(c, _PassPage(b: b, discountText: discountText, canCancel: canCancel))),
  );
}

class _PassPage extends StatefulWidget {
  final Map<String, dynamic> b;
  final String? discountText;
  final bool canCancel;
  const _PassPage({required this.b, this.discountText, this.canCancel = false});

  @override
  State<_PassPage> createState() => _PassPageState();
}

class _PassPageState extends State<_PassPage> {
  bool _busy = false;

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dc) => AlertDialog(
        title: Text(app.tr('Cancel this table?', 'டேபிளை ரத்து செய்யவா?')),
        actions: [TextButton(onPressed: () => Navigator.pop(dc, false), child: Text(app.tr('No', 'வேண்டாம்'))), TextButton(onPressed: () => Navigator.pop(dc, true), child: Text(app.tr('Yes, cancel', 'ஆம், ரத்து'), style: const TextStyle(color: kRed)))],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await BusApi.post('/dine/bookings/${widget.b['bookingId']}/cancel', <String, dynamic>{});
      if (mounted) Navigator.pop(context, 'cancelled');
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        dineMsg(context, dineErr(e));
      }
    }
  }

  Widget _row(String l, String v, {Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(l, style: ts(12.5, color: kMuted)), const SizedBox(width: 12), Expanded(child: Text(v, textAlign: TextAlign.right, style: ts(12.5, weight: FontWeight.w800, color: color ?? kInk)))]),
      );

  @override
  Widget build(BuildContext context) {
    final b = widget.b;
    final hotel = dineHotelName(b);
    final pre = ds(b['preOrderText']);
    final st = ds(b['status']);
    final cancelled = st == 'Cancelled' || st == 'NoShow';
    return Scaffold(
      backgroundColor: kBrandDark,
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A73E8), Color(0xFF1557B0)])),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 64, height: 64, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: Icon(cancelled ? Icons.cancel_rounded : Icons.check_circle_rounded, size: 40, color: cancelled ? kRed : _kEmerald)),
                const SizedBox(height: 12),
                Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5), decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(20)), child: Text(app.tr('TABLE RESERVED • ZERO WAITING', 'டேபிள் பதிவு • காத்திருப்பு இல்லை'), style: ts(10.5, weight: FontWeight.w800, color: Colors.white))),
                const SizedBox(height: 8),
                Text(cancelled ? app.tr('Booking Cancelled', 'பதிவு ரத்து') : app.tr('Your Table is Confirmed!', 'உங்கள் டேபிள் உறுதியானது!'), textAlign: TextAlign.center, style: ts(22, weight: FontWeight.w800, color: Colors.white)),
                const SizedBox(height: 4),
                Text(app.tr('Show this Table Pass at the hotel reception counter when you arrive.', 'வரும்போது இந்த பாஸை ஹோட்டல் வரவேற்பு கவுண்டரில் காட்டவும்.'), textAlign: TextAlign.center, style: ts(12, color: const Color(0xFFD2E3FC), height: 1.4)),
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: kBrandMid, width: 2)),
                  child: Column(children: [
                    Row(children: [
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(app.tr('TABLE TOKEN', 'டேபிள் டோக்கன்'), style: ts(10, weight: FontWeight.w800, color: kBrand)), Text('#${ds(b['bookingNo'])}', style: ts(28, weight: FontWeight.w800))])),
                      Container(width: 48, height: 48, decoration: BoxDecoration(color: _kSky, borderRadius: BorderRadius.circular(14), border: Border.all(color: kBrandMid)), child: const Icon(Icons.qr_code_2_rounded, size: 28, color: kBrand)),
                    ]),
                    const Divider(height: 18, color: Color(0xFFE2E8F0)),
                    _row(app.tr('Hotel', 'ஹோட்டல்'), hotel),
                    _row(app.tr('Seating', 'இருக்கை'), dineSeating(ds(b['seating'])), color: kBrandDark),
                    _row(app.tr('Date & Time', 'நாள் & நேரம்'), '${dineDay(ds(b['bookDate']))} • ${dineTime(ds(b['slotTime']))}'),
                    if (pre.isNotEmpty) ...[
                      const Divider(height: 14, color: Color(0xFFE2E8F0)),
                      Align(alignment: Alignment.centerLeft, child: Text('⚡ ${app.tr('ZERO-WAIT PRE-ORDERED DISHES:', 'முன்கூட்டியே ஆர்டர் செய்த உணவு:')}', style: ts(10, weight: FontWeight.w800, color: _kEmerald))),
                      const SizedBox(height: 3),
                      Align(alignment: Alignment.centerLeft, child: Text(pre, style: ts(12, weight: FontWeight.w700, height: 1.4))),
                    ],
                  ]),
                ),
                const SizedBox(height: 18),
                Row(children: [
                  if (!cancelled) ...[
                    Expanded(child: _bigBtn(widget.discountText ?? app.tr('Pay Hotel Bill', 'பில் செலுத்து'), null, () => Navigator.pop(context, 'pay'), color: const Color(0xFF10B981))),
                    const SizedBox(width: 10),
                  ],
                  Expanded(child: _bigBtn(app.tr('Done', 'சரி'), null, () => Navigator.pop(context), color: Colors.white, fg: kBrandDark)),
                ]),
                if (widget.canCancel && !cancelled)
                  Padding(padding: const EdgeInsets.only(top: 10), child: GestureDetector(onTap: _busy ? null : _cancel, child: Padding(padding: const EdgeInsets.all(8), child: Text(app.tr('Cancel booking', 'பதிவை ரத்து செய்'), style: ts(12.5, weight: FontWeight.w800, color: Colors.white70))))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================ 3. PAY HOTEL BILL ============================
/// Returns the paid bill (map) when the payment went through, else null.
Future<Map<String, dynamic>?> showDinePaySheet(BuildContext context, List<Map<String, dynamic>> hotels, int? hotelId, Map<String, String> settings, {int? bookingId}) {
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (c) => foodScale(c, _PaySheet(hotels: hotels, hotelId: hotelId, settings: settings, bookingId: bookingId)),
  );
}

class _PaySheet extends StatefulWidget {
  final List<Map<String, dynamic>> hotels;
  final int? hotelId;
  final Map<String, String> settings;
  final int? bookingId;
  const _PaySheet({required this.hotels, required this.hotelId, required this.settings, this.bookingId});

  @override
  State<_PaySheet> createState() => _PaySheetState();
}

class _PaySheetState extends State<_PaySheet> {
  late List<Map<String, dynamic>> _hotels;
  int _hid = 0;
  final TextEditingController _amt = TextEditingController();
  String _tab = 'upi';
  bool _busy = false;
  Razorpay? _rzp;
  String? _rzpErr;

  @override
  void initState() {
    super.initState();
    _hotels = [for (final h in widget.hotels) if (h['acceptsBillPay'] != false) h];
    final want = widget.hotelId;
    _hid = _hotels.any((h) => (h['hotelId'] as num).toInt() == want) ? want! : (_hotels.isEmpty ? 0 : (_hotels.first['hotelId'] as num).toInt());
    final on = [for (final t in ['upi', 'card', 'netbanking']) if (_tabOn(t)) t];
    if (on.isNotEmpty) _tab = on.first;
    _amt.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _rzp?.clear();
    _amt.dispose();
    super.dispose();
  }

  bool _tabOn(String t) {
    final key = t == 'upi' ? 'Dine.UpiEnabled' : (t == 'card' ? 'Dine.CardEnabled' : 'Dine.NetBankingEnabled');
    return (widget.settings[key] ?? '1') != '0';
  }

  Map<String, dynamic> get _hotel => _hotels.firstWhere((h) => (h['hotelId'] as num).toInt() == _hid, orElse: () => <String, dynamic>{});
  double get _pct => dn(_hotel['discountPct']);
  double get _bill => double.tryParse(_amt.text.trim()) ?? 0;
  double get _disc => (_bill * _pct / 100 * 100).round() / 100;
  double get _net => _bill - _disc;
  String get _payMode => _tab == 'upi' ? 'UPI' : (_tab == 'card' ? 'Card' : 'Net Banking');
  String _m(double v) => '₹${v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2)}';

  List<int> get _presets => (widget.settings['Dine.BillPresets'] ?? '450,850,1200,2000').split(',').map((e) => int.tryParse(e.trim()) ?? 0).where((e) => e > 0).toList();

  Future<void> _pay() async {
    final min = double.tryParse(widget.settings['Dine.MinBill'] ?? '10') ?? 10;
    if (_hid == 0 || _bill < min) {
      dineMsg(context, app.tr('Enter the hotel bill amount.', 'ஹோட்டல் பில் தொகையை உள்ளிடவும்.'));
      return;
    }
    if (!await requireLogin(context, whyEn: 'Please login to pay the bill.', whyTa: 'பில் செலுத்த உள்நுழையவும்.')) return;
    setState(() => _busy = true);
    try {
      final bill = await _payOnline();
      if (!mounted) return;
      if (bill == null) {
        setState(() => _busy = false);
        if (_rzpErr != null) dineMsg(context, _rzpErr!);
        return;
      }
      Navigator.pop(context, bill);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        dineMsg(context, dineErr(e));
      }
    }
  }

  /// Server works out the discount and makes the Razorpay order, Razorpay takes the money, the server checks it and writes the receipt.
  Future<Map<String, dynamic>?> _payOnline() async {
    _rzpErr = null;
    final c = await BusApi.post('/dine/pay/create', <String, dynamic>{'hotelId': _hid, 'amount': _bill, if (widget.bookingId != null) 'bookingId': widget.bookingId, 'payMode': _payMode});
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
      'description': app.tr('Hotel bill - ${dineName(_hotel)}', 'ஹோட்டல் பில் - ${dineName(_hotel)}'),
      'prefill': prefill,
      'theme': <String, dynamic>{'color': '#1A73E8'},
      'retry': <String, dynamic>{'enabled': true, 'max_count': 2},
    });
    final ok = await done.future;
    _rzp?.clear();
    _rzp = null;
    if (ok == null) return null;
    try {
      final r = await BusApi.post('/food/pay/verify', <String, dynamic>{'rzpOrderId': ok.orderId, 'rzpPaymentId': ok.paymentId, 'signature': ok.signature});
      return r is Map && r['bill'] is Map ? Map<String, dynamic>.from(r['bill'] as Map) : <String, dynamic>{};
    } catch (e) {
      // the money is taken: the webhook writes the receipt, or the amount is refunded - never let the customer pay twice
      final m = dineErr(e);
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (dc) => AlertDialog(
            title: Text(app.tr('Payment received', 'பணம் பெறப்பட்டது')),
            content: Text(app.tr('$m\nPlease check again in a minute. If no receipt appears, the amount is refunded automatically.', '$m\nஒரு நிமிடம் கழித்து பாருங்கள். ரசீது வரவில்லை என்றால் பணம் தானாக திரும்ப வரும்.')),
            actions: [TextButton(onPressed: () => Navigator.pop(dc), child: const Text('OK'))],
          ),
        );
        if (mounted) Navigator.pop(context);
      }
      return null;
    }
  }

  Widget _kv(String l, String v, {Color? color, bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3.5),
        child: Row(children: [Expanded(child: Text(l, style: ts(bold ? 14 : 12.5, weight: bold ? FontWeight.w800 : FontWeight.w500, color: bold ? kInk : const Color(0xFF475569)))), Text(v, style: ts(bold ? 16 : 12.5, weight: FontWeight.w800, color: color ?? (bold ? kBrand : kInk)))]),
      );

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final tabs = [for (final t in ['upi', 'card', 'netbanking']) if (_tabOn(t)) t];
    String tabName(String t) => t == 'upi' ? 'UPI' : (t == 'card' ? app.tr('Card', 'கார்டு') : app.tr('Net Banking', 'நெட் பேங்கிங்'));
    final valid = _bill > 0 && _hid != 0;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.93),
        padding: EdgeInsets.fromLTRB(20, 12, 20, 14 + MediaQuery.of(context).padding.bottom),
        decoration: _sheetDeco(),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _grab(),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('I ❤️ APK ${app.tr('DINE-OUT BILL PAY', 'டைன்-அவுட் பில் பே')}', style: ts(10, weight: FontWeight.w800, color: _kEmerald)), Text(app.tr('Pay Hotel Bill & Save', 'ஹோட்டல் பில் செலுத்தி சேமிக்கவும்'), style: ts(16, weight: FontWeight.w800))])),
            _closeBtn(context),
          ]),
          const Divider(height: 20, color: Color(0xFFE2E8F0)),
          Flexible(
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(app.tr('Select Partner Hotel', 'ஹோட்டலை தேர்வு செய்'), style: ts(12.5, weight: FontWeight.w800)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: _kSky, borderRadius: BorderRadius.circular(16), border: Border.all(color: kBrandMid.withOpacity(0.7))),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: _hotels.any((h) => (h['hotelId'] as num).toInt() == _hid) ? _hid : null,
                      isExpanded: true,
                      items: [for (final h in _hotels) DropdownMenuItem<int>(value: (h['hotelId'] as num).toInt(), child: Text('${dineName(h)} (${dn(h['discountPct']).toStringAsFixed(dn(h['discountPct']) == dn(h['discountPct']).roundToDouble() ? 0 : 1)}% OFF)', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, weight: FontWeight.w800)))],
                      onChanged: (v) => setState(() => _hid = v ?? _hid),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: _kSky, borderRadius: BorderRadius.circular(18), border: Border.all(color: kBrandMid, width: 2)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(app.tr('ENTER HOTEL BILL AMOUNT', 'ஹோட்டல் பில் தொகை'), style: ts(10.5, weight: FontWeight.w800, color: kBrandDark))),
                      if (_pct > 0) Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: const Color(0xFFD1FAE5), borderRadius: BorderRadius.circular(20)), child: Text(app.tr('${_pct.toStringAsFixed(_pct == _pct.roundToDouble() ? 0 : 1)}% OFF Active', '${_pct.toStringAsFixed(_pct == _pct.roundToDouble() ? 0 : 1)}% தள்ளுபடி'), style: ts(10, weight: FontWeight.w800, color: const Color(0xFF065F46)))),
                    ]),
                    Row(children: [
                      Text('₹', style: ts(24, weight: FontWeight.w800)),
                      const SizedBox(width: 4),
                      Expanded(
                        child: TextField(
                          controller: _amt,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          style: ts(24, weight: FontWeight.w800),
                          decoration: const InputDecoration(border: InputBorder.none, hintText: '0', isDense: true),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text('${app.tr('Quick', 'விரைவு')}:', style: ts(10.5, color: kMuted, weight: FontWeight.w700)),
                      for (final p in _presets)
                        GestureDetector(
                          onTap: () => _amt.text = '$p',
                          child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(9), border: Border.all(color: kBrandMid.withOpacity(0.8))), child: Text('₹$p', style: ts(11, weight: FontWeight.w800, color: kBrandDark))),
                        ),
                    ]),
                  ]),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE2E8F0))),
                  child: Column(children: [
                    _kv(app.tr('Hotel Bill Amount', 'ஹோட்டல் பில்'), _m(_bill)),
                    _kv(app.tr('Dine-Out Instant Discount (${_pct.toStringAsFixed(_pct == _pct.roundToDouble() ? 0 : 1)}% OFF)', 'டைன்-அவுட் தள்ளுபடி (${_pct.toStringAsFixed(_pct == _pct.roundToDouble() ? 0 : 1)}%)'), '-${_m(_disc)}', color: kGreen),
                    _kv(app.tr('Convenience Fee', 'சேவை கட்டணம்'), app.tr('₹0 FREE', '₹0 இலவசம்'), color: kGreen),
                    const Divider(height: 12, color: Color(0xFFE2E8F0)),
                    _kv(app.tr('Net Payable', 'செலுத்த வேண்டியது'), _m(_net), bold: true),
                  ]),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: _kSky.withOpacity(0.7), borderRadius: BorderRadius.circular(20), border: Border.all(color: kBrandMid.withOpacity(0.7))),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [Expanded(child: Text(app.tr('PAYMENT METHOD', 'பணம் செலுத்தும் முறை'), style: ts(10.5, weight: FontWeight.w800))), Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: const Color(0xFFE0F2FE), borderRadius: BorderRadius.circular(20)), child: Text(app.tr('100% Secure', '100% பாதுகாப்பு'), style: ts(10, weight: FontWeight.w800, color: kBrandDark)))]),
                    const SizedBox(height: 8),
                    if (tabs.isEmpty)
                      Text(app.tr('Online payment is off now. Please pay at the hotel counter.', 'ஆன்லைன் பணம் இப்போது இல்லை. ஹோட்டல் கவுண்டரில் செலுத்தவும்.'), style: ts(12, color: kRed))
                    else ...[
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(color: const Color(0xFFE0F2FE), borderRadius: BorderRadius.circular(16)),
                        child: Row(children: [
                          for (final t in tabs)
                            Expanded(
                              child: GestureDetector(
                                onTap: () => setState(() => _tab = t),
                                child: Container(padding: const EdgeInsets.symmetric(vertical: 9), alignment: Alignment.center, decoration: BoxDecoration(color: _tab == t ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(12)), child: Text(tabName(t), maxLines: 1, style: ts(12, weight: FontWeight.w800, color: _tab == t ? kBrand : const Color(0xFF475569)))),
                              ),
                            ),
                        ]),
                      ),
                      const SizedBox(height: 8),
                      Text(_tab == 'upi' ? app.tr('Pay with any UPI app (GPay, PhonePe, Paytm, BHIM) on the secure Razorpay screen.', 'பாதுகாப்பான Razorpay திரையில் எந்த UPI செயலியிலும் செலுத்தலாம்.') : (_tab == 'card' ? app.tr('Enter card details on the secure Razorpay screen. We never see them.', 'கார்டு விவரங்களை பாதுகாப்பான Razorpay திரையில் உள்ளிடவும்.') : app.tr('Choose your bank on the secure Razorpay screen.', 'பாதுகாப்பான Razorpay திரையில் வங்கியை தேர்வு செய்யவும்.')), style: ts(11, color: kMuted, height: 1.4)),
                    ],
                  ]),
                ),
                const SizedBox(height: 4),
              ]),
            ),
          ),
          const SizedBox(height: 10),
          _bigBtn(valid ? app.tr('Pay ${_m(_net)} via $_payMode', '${_m(_net)} செலுத்து • $_payMode') : app.tr('Enter bill amount', 'பில் தொகையை உள்ளிடவும்'), Icons.lock_rounded, valid && tabs.isNotEmpty ? _pay : null, busy: _busy),
        ]),
      ),
    );
  }
}

// ============================ 4. RECEIPT ============================
Future<void> showDineReceipt(BuildContext context, Map<String, dynamic> bill) {
  return Navigator.push<void>(
    context,
    MaterialPageRoute<void>(fullscreenDialog: true, builder: (c) => foodScale(c, _ReceiptPage(bill: bill))),
  );
}

class _ReceiptPage extends StatelessWidget {
  final Map<String, dynamic> bill;
  const _ReceiptPage({required this.bill});

  String _m(double v) => '₹${v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2)}';

  Widget _row(String l, String v, {Color? color, bool big = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [Expanded(child: Text(l, style: ts(big ? 14 : 12.5, weight: big ? FontWeight.w800 : FontWeight.w500, color: big ? kInk : kMuted))), const SizedBox(width: 10), Flexible(child: Text(v, textAlign: TextAlign.right, style: ts(big ? 17 : 12.5, weight: FontWeight.w800, color: color ?? kInk)))]),
      );

  @override
  Widget build(BuildContext context) {
    final b = bill;
    final disc = dn(b['discountAmt']);
    return Scaffold(
      backgroundColor: kBrandDark,
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A73E8), Color(0xFF1557B0)])),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 64, height: 64, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: const Icon(Icons.check_circle_rounded, size: 40, color: _kEmerald)),
                const SizedBox(height: 12),
                Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5), decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(20)), child: Text('${app.tr('RECEIPT', 'ரசீது')} #${ds(b['receiptNo'])} • ${app.tr('PAID', 'செலுத்தப்பட்டது')}', style: ts(10.5, weight: FontWeight.w800, color: Colors.white))),
                const SizedBox(height: 8),
                Text(app.tr('Hotel Bill Paid!', 'ஹோட்டல் பில் செலுத்தப்பட்டது!'), textAlign: TextAlign.center, style: ts(22, weight: FontWeight.w800, color: Colors.white)),
                if (disc > 0) ...[
                  const SizedBox(height: 4),
                  Text('🎉 ${app.tr('You saved ${_m(disc)} with I ❤️ APK Dine-Out!', 'I ❤️ APK Dine-Out மூலம் ${_m(disc)} சேமித்தீர்கள்!')}', textAlign: TextAlign.center, style: ts(12.5, weight: FontWeight.w800, color: const Color(0xFFA7F3D0))),
                ],
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
                  child: Column(children: [
                    _row(app.tr('Paid To', 'செலுத்தியது'), dineHotelName(b)),
                    const Divider(height: 12, color: Color(0xFFE2E8F0)),
                    _row(app.tr('Original Hotel Bill', 'ஹோட்டல் பில்'), _m(dn(b['billAmount']))),
                    _row(app.tr('Dine-Out Instant Savings', 'டைன்-அவுட் சேமிப்பு'), '-${_m(disc)}', color: kGreen),
                    _row(app.tr('Payment Mode', 'பணம் செலுத்திய முறை'), ds(b['payMode']).isEmpty ? 'Online' : ds(b['payMode']), color: kBrandDark),
                    const Divider(height: 12, color: Color(0xFFE2E8F0)),
                    _row(app.tr('Total Paid', 'மொத்தம் செலுத்தியது'), _m(dn(b['netAmount'])), color: _kEmerald, big: true),
                  ]),
                ),
                const SizedBox(height: 14),
                Text(app.tr('Show this green receipt screen at the hotel cash counter before leaving.', 'கிளம்பும் முன் இந்த பச்சை ரசீதை ஹோட்டல் கேஷ் கவுண்டரில் காட்டவும்.'), textAlign: TextAlign.center, style: ts(11.5, color: const Color(0xFFD2E3FC), height: 1.4)),
                const SizedBox(height: 18),
                SizedBox(width: 200, child: _bigBtn(app.tr('Done', 'சரி'), null, () => Navigator.pop(context), color: Colors.white, fg: kBrandDark)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
