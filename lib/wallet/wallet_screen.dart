import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../app_state.dart';
import '../auth/auth_service.dart';
import '../bus/bus_api.dart';
import '../bus/bus_widgets.dart';
import '../screen_header.dart';
import '../theme.dart';
import 'wallet_store.dart';

const Color kWTeal = Color(0xFF176355);
const Color kWBlue = Color(0xFF1D63DC);
const Color kWBg = Color(0xFFF7F9FA);

const LinearGradient kWalletGradient = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF176355), Color(0xFF165F6B), Color(0xFF1D63DC)]);

/// "Today, 10:20 AM" / "Yesterday, 04:45 PM" / "28 Nov, 06:15 PM". The server sends UTC.
String wWhen(dynamic v) {
  final raw = wStr(v);
  if (raw.isEmpty) return '';
  final d = DateTime.tryParse(raw.endsWith('Z') ? raw : '${raw}Z')?.toLocal();
  if (d == null) return '';
  final now = DateTime.now();
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final time = '${h12.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')} ${d.hour >= 12 ? 'PM' : 'AM'}';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  if (days == 0) return '${app.tr('Today', 'இன்று')}, $time';
  if (days == 1) return '${app.tr('Yesterday', 'நேற்று')}, $time';
  return '${d.day} ${m[d.month - 1]}, $time';
}

/// Small wallet card on the Me / Settings screen. Tap opens My Wallet.
class WalletMeCard extends StatefulWidget {
  const WalletMeCard({super.key});

  @override
  State<WalletMeCard> createState() => _WalletMeCardState();
}

class _WalletMeCardState extends State<WalletMeCard> {
  @override
  void initState() {
    super.initState();
    if (!wallet.loaded) wallet.load();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([app, wallet]),
      builder: (context, _) {
        final amount = wallet.hidden ? '••••••' : wMoney(wallet.balance);
        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => openWallet(context),
            child: Ink(
              decoration: BoxDecoration(gradient: kWalletGradient, borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: Color(0x29176355), blurRadius: 18, offset: Offset(0, 8))]),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: Colors.white.withAlpha(38), borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.account_balance_wallet_outlined, color: Colors.white, size: 21),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(app.tr('My Wallet', 'என் வாலட்'), style: ts(bs(11.5), weight: FontWeight.w500, color: const Color(0xFFCCFBF1))),
                        const SizedBox(height: 3),
                        Text(amount, style: ts(18, weight: FontWeight.w700, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                  _EyeButton(onTap: wallet.toggleHidden, hidden: wallet.hidden),
                  const SizedBox(width: 2),
                  const Icon(Icons.chevron_right_rounded, color: Colors.white70),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _EyeButton extends StatelessWidget {
  final VoidCallback onTap;
  final bool hidden;
  const _EyeButton({required this.onTap, required this.hidden});

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: onTap,
      radius: 22,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(color: Colors.white.withAlpha(38), shape: BoxShape.circle),
        child: Icon(hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: Colors.white, size: 18),
      ),
    );
  }
}

void openWallet(BuildContext context) {
  Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const WalletScreen()));
}

/// My Wallet: balance, Add Money (Razorpay), Withdraw to UPI, transactions.
class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  String _filter = 'all'; // all / credited / withdrawn

  @override
  void initState() {
    super.initState();
    wallet.load();
  }

  List<Map<String, dynamic>> get _shown => wallet.txns.where((t) => _filter == 'all' || wStr(t['type']) == _filter).toList();

  Future<void> _add() async {
    final ok = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, backgroundColor: Colors.transparent, builder: (_) => const _AddMoneySheet());
    if (ok == true) await wallet.load();
  }

  Future<void> _withdraw() async {
    final ok = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, backgroundColor: Colors.transparent, builder: (_) => const _WithdrawSheet());
    if (ok == true) await wallet.load();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([app, wallet]),
      builder: (context, _) {
        return Scaffold(
          backgroundColor: kWBg,
          body: HeaderColumn(
            children: [
              ScreenHeader(
                kind: HeaderKind.wallet,
                title: app.tr('My Wallet', 'என் வாலட்'),
                subtitle: '${auth.name.isEmpty ? '' : '${auth.name} • '}+91 ${auth.mobile}',
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: wallet.load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
                    children: [_balanceCard(), const SizedBox(height: 12), _txnCard()],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _mask(double v) => wallet.hidden ? '••••••' : wMoney(v);

  Widget _balanceCard() {
    return Container(
      decoration: BoxDecoration(gradient: kWalletGradient, borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Color(0x29176355), blurRadius: 22, offset: Offset(0, 8))]),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(app.tr('AVAILABLE BALANCE', 'கிடைக்கும் இருப்பு'), style: ts(11, weight: FontWeight.w700, color: const Color(0xFFCCFBF1)))),
              _EyeButton(onTap: wallet.toggleHidden, hidden: wallet.hidden),
            ],
          ),
          const SizedBox(height: 4),
          Text(_mask(wallet.balance), style: ts(28, weight: FontWeight.w800, color: Colors.white)),
          const SizedBox(height: 4),
          Text(app.tr('Withdrawable (added money): ${_mask(wallet.withdrawable)}', 'எடுக்கக்கூடியது (நீங்கள் சேர்த்தது): ${_mask(wallet.withdrawable)}'), style: ts(11.5, weight: FontWeight.w600, color: const Color(0xFFCCFBF1))),
          if (wallet.pending > 0) ...[
            const SizedBox(height: 4),
            Text(app.tr('${wMoney(wallet.pending)} withdrawal waiting to be paid', '${wMoney(wallet.pending)} பணம் எடுப்பு செலுத்த காத்திருக்கிறது'), style: ts(11.5, color: const Color(0xFFFDE68A))),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _actionBtn(app.tr('+ Add Money', '+ பணம் சேர்'), filled: false, onTap: wallet.enabled ? _add : null)),
              const SizedBox(width: 10),
              Expanded(child: _actionBtn(app.tr('Withdraw', 'பணம் எடு'), filled: true, onTap: wallet.enabled ? _withdraw : null)),
            ],
          ),
          if (!wallet.enabled && wallet.loaded) ...[
            const SizedBox(height: 8),
            Text(app.tr('Wallet is switched off for now.', 'வாலட் தற்போது நிறுத்தப்பட்டுள்ளது.'), style: ts(11.5, color: Colors.white70)),
          ],
          const SizedBox(height: 14),
          Container(height: 1, color: Colors.white.withAlpha(38)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _sumTile(app.tr('Total Earned', 'மொத்த வரவு'), _mask(wallet.earned))),
              const SizedBox(width: 10),
              Expanded(child: _sumTile(app.tr('Total Withdrawn', 'மொத்த எடுப்பு'), _mask(wallet.withdrawn))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _actionBtn(String label, {required bool filled, required VoidCallback? onTap}) {
    return SizedBox(
      height: 42,
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          backgroundColor: filled ? Colors.white : Colors.white.withAlpha(38),
          disabledBackgroundColor: Colors.white.withAlpha(20),
          foregroundColor: filled ? kWBlue : Colors.white,
          disabledForegroundColor: Colors.white54,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: filled ? Colors.transparent : Colors.white.withAlpha(50))),
        ),
        child: Text(label, style: ts(12.5, weight: FontWeight.w700, color: filled ? kWBlue : Colors.white), maxLines: 1),
      ),
    );
  }

  Widget _sumTile(String t, String v) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: Colors.white.withAlpha(26), borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t, style: ts(10.5, color: const Color(0xFFCCFBF1))),
          const SizedBox(height: 2),
          Text(v, style: ts(13.5, weight: FontWeight.w700, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _tab(String id, String label) {
    final on = _filter == id;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _filter = id),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: on ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(9), boxShadow: on ? const [BoxShadow(color: Color(0x14000000), blurRadius: 3, offset: Offset(0, 1))] : null),
          alignment: Alignment.center,
          child: Text(label, style: ts(11.5, weight: on ? FontWeight.w700 : FontWeight.w600, color: on ? kWBlue : kMuted)),
        ),
      ),
    );
  }

  Widget _txnCard() {
    final list = _shown;
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0x0D0F172A)), boxShadow: const [BoxShadow(color: Color(0x0A0F172A), blurRadius: 10, offset: Offset(0, 2))]),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(app.tr('Transactions', 'பரிவர்த்தனைகள்'), style: ts(14, weight: FontWeight.w700))),
              Text(app.tr('${list.length} ${list.length == 1 ? 'item' : 'items'}', '${list.length} பதிவுகள்'), style: ts(11, weight: FontWeight.w600, color: const Color(0xFF94A3B8))),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE2E8F0))),
            child: Row(children: [_tab('all', app.tr('All', 'அனைத்தும்')), _tab('credited', app.tr('Credited', 'வரவு')), _tab('withdrawn', app.tr('Withdrawn', 'எடுப்பு'))]),
          ),
          const SizedBox(height: 6),
          if (wallet.loading && !wallet.loaded)
            const Padding(padding: EdgeInsets.symmetric(vertical: 30), child: Center(child: CircularProgressIndicator()))
          else if (wallet.error != null && !wallet.loaded)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Column(children: [
                Text(wallet.error!, textAlign: TextAlign.center, style: ts(12.5, color: kMuted)),
                TextButton(onPressed: wallet.load, child: Text(app.tr('Try again', 'மீண்டும் முயல்'))),
              ]),
            )
          else if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 26),
              child: Center(child: Text(_filter == 'all' ? app.tr('No transactions yet.', 'பரிவர்த்தனைகள் இல்லை.') : app.tr('No $_filter transactions yet.', 'இந்தப் பிரிவில் பதிவுகள் இல்லை.'), style: ts(12, weight: FontWeight.w500, color: const Color(0xFF94A3B8)))),
            )
          else
            for (var i = 0; i < list.length; i++) ...[
              if (i > 0) const Divider(height: 1, color: Color(0xFFF1F5F9)),
              _txnRow(list[i]),
            ],
        ],
      ),
    );
  }

  Widget _txnRow(Map<String, dynamic> t) {
    final credited = wStr(t['type']) == 'credited';
    final title = app.lang == 'ta' && wStr(t['titleTa']).isNotEmpty ? wStr(t['titleTa']) : wStr(t['titleEn']);
    final amtColor = credited ? const Color(0xFF059669) : const Color(0xFFE11D48);
    final wd = wStr(t['withdrawStatus']);
    String label;
    Color labelColor = const Color(0xFF94A3B8);
    if (!credited && wd.isNotEmpty) {
      if (wd == 'Pending') {
        label = app.tr('Pending', 'காத்திருப்பு');
        labelColor = const Color(0xFFD97706);
      } else if (wd == 'Paid') {
        label = app.tr('Paid', 'செலுத்தப்பட்டது');
        labelColor = const Color(0xFF059669);
      } else {
        label = app.tr('Returned', 'திரும்பியது');
      }
    } else {
      label = credited ? app.tr('Credited', 'வரவு') : app.tr('Withdrawn', 'எடுப்பு');
    }
    final utr = wStr(t['utrNo']);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(color: credited ? const Color(0xFFECFDF5) : const Color(0xFFFFF1F2), shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Icon(credited ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded, size: 17, color: amtColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(12.5, weight: FontWeight.w600, color: const Color(0xFF1E293B))),
                const SizedBox(height: 2),
                Text(utr.isEmpty ? wWhen(t['createdAt']) : '${wWhen(t['createdAt'])} • UTR $utr', style: ts(10.5, color: const Color(0xFF94A3B8))),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(wallet.hidden ? '••••••' : '${credited ? '+' : '-'} ${wMoney(wNum(t['amount']))}', style: ts(12.5, weight: FontWeight.w700, color: amtColor)),
              const SizedBox(height: 2),
              Text(label, style: ts(10, weight: FontWeight.w600, color: labelColor)),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- sheets

/// Shared look of the two bottom sheets.
Widget _sheetFrame(BuildContext context, {required String title, required String sub, required List<Widget> children}) {
  return Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
    child: Container(
      decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: const Color(0xFFE2E8F0), borderRadius: BorderRadius.circular(4)))),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: ts(15.5, weight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(sub, style: ts(11.5, color: kMuted)),
                      ],
                    ),
                  ),
                  InkResponse(
                    onTap: () => Navigator.pop(context, false),
                    child: Container(width: 30, height: 30, decoration: const BoxDecoration(color: Color(0xFFF1F5F9), shape: BoxShape.circle), child: const Icon(Icons.close_rounded, size: 17, color: kMuted)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ...children,
            ],
          ),
        ),
      ),
    ),
  );
}

InputDecoration _fieldDeco(String hint, {String? prefix}) => InputDecoration(
      hintText: hint,
      prefixText: prefix,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kWBlue, width: 1.5)),
    );

class _AddMoneySheet extends StatefulWidget {
  const _AddMoneySheet();

  @override
  State<_AddMoneySheet> createState() => _AddMoneySheetState();
}

class _AddMoneySheetState extends State<_AddMoneySheet> {
  final TextEditingController _amt = TextEditingController(text: '100');
  Razorpay? _rzp;
  bool _busy = false;
  String? _err;
  String? _ok;

  @override
  void dispose() {
    _rzp?.clear();
    _amt.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final a = double.tryParse(_amt.text.trim());
    if (a == null || a <= 0) {
      setState(() => _err = app.tr('Please enter a valid amount greater than ₹0.', 'சரியான தொகையை உள்ளிடவும் (₹0-க்கு மேல்).'));
      return;
    }
    if (a < wallet.minAdd || a > wallet.maxAdd) {
      setState(() => _err = app.tr('You can add ₹${wallet.minAdd.toStringAsFixed(0)} to ₹${wallet.maxAdd.toStringAsFixed(0)} at a time.', 'ஒரு முறை ₹${wallet.minAdd.toStringAsFixed(0)} முதல் ₹${wallet.maxAdd.toStringAsFixed(0)} வரை சேர்க்கலாம்.'));
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final c = await BusApi.post('/wallet/pay/create', <String, dynamic>{'amount': a});
      if (c is! Map) throw 'Could not start the payment.';
      final done = Completer<PaymentSuccessResponse?>();
      String? rzpErr;
      _rzp?.clear();
      final rz = Razorpay();
      _rzp = rz;
      rz.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse r) {
        if (!done.isCompleted) done.complete(r);
      });
      rz.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse r) {
        final m = (r.message ?? '').toString();
        rzpErr = m.isEmpty || m.toLowerCase().contains('cancel') ? null : m;
        if (!done.isCompleted) done.complete(null);
      });
      rz.on(Razorpay.EVENT_EXTERNAL_WALLET, (ExternalWalletResponse r) {});
      final prefill = <String, dynamic>{};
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
        'description': app.tr('Wallet top-up', 'வாலட் டாப்-அப்'),
        'prefill': prefill,
        'theme': <String, dynamic>{'color': '#176355'},
        'retry': <String, dynamic>{'enabled': true, 'max_count': 2},
      });
      final paid = await done.future;
      _rzp?.clear();
      _rzp = null;
      if (paid == null) {
        if (mounted) setState(() {
          _busy = false;
          _err = rzpErr;
        });
        return;
      }
      try {
        await BusApi.post('/food/pay/verify', <String, dynamic>{'rzpOrderId': paid.orderId, 'rzpPaymentId': paid.paymentId, 'signature': paid.signature});
      } catch (e) {
        // the money is taken: the webhook adds it to the wallet, or the amount is refunded
        if (mounted) {
          setState(() {
            _busy = false;
            _err = app.tr('${BusApi.friendly(e)}\nPlease check your wallet again in a minute.', '${BusApi.friendly(e)}\nஒரு நிமிடம் கழித்து வாலட்டை பாருங்கள்.');
          });
        }
        return;
      }
      await wallet.load();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _ok = app.tr('${wMoney(a)} added to your wallet', '${wMoney(a)} உங்கள் வாலட்டில் சேர்க்கப்பட்டது');
      });
      final nav = Navigator.of(context);
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      if (nav.mounted) nav.pop(true);
    } catch (e) {
      if (mounted) setState(() {
        _busy = false;
        _err = BusApi.friendly(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return _sheetFrame(
      context,
      title: app.tr('Add Money to Wallet', 'வாலட்டில் பணம் சேர்'),
      sub: app.tr('Pay with any UPI app, card or net banking', 'எந்த UPI செயலி, கார்டு, நெட் பேங்கிங் மூலம் செலுத்தலாம்'),
      children: [
        Row(
          children: [
            for (final v in const [100, 250, 500]) ...[
              Expanded(
                child: GestureDetector(
                  onTap: _busy ? null : () => setState(() {
                    _amt.text = '$v';
                    _err = null;
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFBFDBFE))),
                    alignment: Alignment.center,
                    child: Text('+ ₹$v', style: ts(12.5, weight: FontWeight.w800, color: kWBlue)),
                  ),
                ),
              ),
              if (v != 500) const SizedBox(width: 8),
            ],
          ],
        ),
        const SizedBox(height: 12),
        Text(app.tr('Amount to Add (₹)', 'சேர்க்கும் தொகை (₹)'), style: ts(11.5, weight: FontWeight.w600, color: kMuted)),
        const SizedBox(height: 5),
        TextField(
          controller: _amt,
          enabled: !_busy,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
          style: ts(15, weight: FontWeight.w700),
          decoration: _fieldDeco(app.tr('Enter amount', 'தொகை'), prefix: '₹ '),
        ),
        if (_err != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_err!, style: ts(11.5, weight: FontWeight.w600, color: const Color(0xFFDC2626)))),
        if (_ok != null)
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFA7F3D0))),
            child: Text(_ok!, style: ts(12, weight: FontWeight.w600, color: const Color(0xFF047857))),
          ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: _sheetBtn(app.tr('Cancel', 'ரத்து'), primary: false, onTap: _busy ? null : () => Navigator.pop(context, false))),
            const SizedBox(width: 10),
            Expanded(child: _sheetBtn(_busy ? app.tr('Please wait...', 'காத்திருக்கவும்...') : app.tr('Add to Wallet', 'வாலட்டில் சேர்'), primary: true, onTap: _busy || _ok != null ? null : _submit)),
          ],
        ),
      ],
    );
  }
}

Widget _sheetBtn(String label, {required bool primary, required VoidCallback? onTap}) {
  return SizedBox(
    height: 44,
    child: TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        backgroundColor: primary ? kWBlue : const Color(0xFFF1F5F9),
        disabledBackgroundColor: primary ? const Color(0xFF93B4F0) : const Color(0xFFF1F5F9),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Text(label, style: ts(12.5, weight: FontWeight.w700, color: primary ? Colors.white : const Color(0xFF334155)), maxLines: 1),
    ),
  );
}

class _WithdrawSheet extends StatefulWidget {
  const _WithdrawSheet();

  @override
  State<_WithdrawSheet> createState() => _WithdrawSheetState();
}

class _WithdrawSheetState extends State<_WithdrawSheet> {
  final TextEditingController _upi = TextEditingController();
  final TextEditingController _amt = TextEditingController();
  bool _busy = false;
  String? _err;
  String? _ok;

  @override
  void dispose() {
    _upi.dispose();
    _amt.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final upi = _upi.text.trim();
    final a = double.tryParse(_amt.text.trim());
    if (upi.length < 5 || !upi.contains('@') || upi.startsWith('@') || upi.endsWith('@') || upi.contains(' ')) {
      setState(() => _err = app.tr('Please enter a valid UPI ID.', 'சரியான UPI ID-ஐ உள்ளிடவும்.'));
      return;
    }
    if (a == null || a <= 0) {
      setState(() => _err = app.tr('Please enter a valid withdrawal amount.', 'சரியான தொகையை உள்ளிடவும்.'));
      return;
    }
    if (a > wallet.withdrawable) {
      setState(() => _err = a > wallet.balance
          ? app.tr('Amount exceeds available wallet balance.', 'தொகை வாலட் இருப்பை விட அதிகம்.')
          : app.tr('Only the money you added yourself can be withdrawn (up to ${wMoney(wallet.withdrawable)}). Rewards and offer money are for use in the app.', 'நீங்கள் சேர்த்த பணத்தை மட்டுமே எடுக்க முடியும் (அதிகபட்சம் ${wMoney(wallet.withdrawable)}). வெகுமதி / சலுகை பணம் ஆப்-இல் பயன்படுத்த மட்டுமே.'));
      return;
    }
    if (a < wallet.minWithdraw || a > wallet.maxWithdraw) {
      setState(() => _err = app.tr('You can withdraw ₹${wallet.minWithdraw.toStringAsFixed(0)} to ₹${wallet.maxWithdraw.toStringAsFixed(0)} at a time.', 'ஒரு முறை ₹${wallet.minWithdraw.toStringAsFixed(0)} முதல் ₹${wallet.maxWithdraw.toStringAsFixed(0)} வரை எடுக்கலாம்.'));
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await BusApi.post('/wallet/withdraw', <String, dynamic>{'amount': a, 'upiId': upi});
      await wallet.load();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _ok = app.tr('Withdrawal requested: ${wMoney(a)} to $upi', 'பணம் எடுப்பு கோரிக்கை: ${wMoney(a)} - $upi');
      });
      final nav = Navigator.of(context);
      await Future<void>.delayed(const Duration(milliseconds: 1300));
      if (nav.mounted) nav.pop(true);
    } catch (e) {
      if (mounted) setState(() {
        _busy = false;
        _err = BusApi.friendly(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final note = app.tr(wallet.settings['Wallet.WithdrawNoteEn'] ?? '', wallet.settings['Wallet.WithdrawNoteTa'] ?? '');
    return _sheetFrame(
      context,
      title: app.tr('Withdraw to UPI', 'UPI-க்கு பணம் எடு'),
      sub: app.tr('Withdrawable (added money): ${wMoney(wallet.withdrawable)}', 'எடுக்கக்கூடியது (நீங்கள் சேர்த்தது): ${wMoney(wallet.withdrawable)}'),
      children: [
        Text('UPI ID', style: ts(11.5, weight: FontWeight.w600, color: kMuted)),
        const SizedBox(height: 5),
        TextField(
          controller: _upi,
          enabled: !_busy,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s')), LengthLimitingTextInputFormatter(60)],
          style: ts(13.5, weight: FontWeight.w600),
          decoration: _fieldDeco('name@bank'),
        ),
        const SizedBox(height: 10),
        Text(app.tr('Amount (₹)', 'தொகை (₹)'), style: ts(11.5, weight: FontWeight.w600, color: kMuted)),
        const SizedBox(height: 5),
        TextField(
          controller: _amt,
          enabled: !_busy,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
          style: ts(15, weight: FontWeight.w700),
          decoration: _fieldDeco(app.tr('Enter amount', 'தொகை'), prefix: '₹ '),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(app.tr('You can withdraw only the money you added yourself. Rewards and offer money are for use in the app.', 'நீங்கள் சேர்த்த பணத்தை மட்டுமே எடுக்க முடியும். வெகுமதி / சலுகை பணம் ஆப்-இல் பயன்படுத்த மட்டுமே.'), style: ts(11, weight: FontWeight.w600, color: const Color(0xFF0F766E), height: 1.4)),
        ),
        if (note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(note, style: ts(11, color: kMuted, height: 1.4))),
        if (_err != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_err!, style: ts(11.5, weight: FontWeight.w600, color: const Color(0xFFDC2626)))),
        if (_ok != null)
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFA7F3D0))),
            child: Text(_ok!, style: ts(12, weight: FontWeight.w600, color: const Color(0xFF047857))),
          ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: _sheetBtn(app.tr('Cancel', 'ரத்து'), primary: false, onTap: _busy ? null : () => Navigator.pop(context, false))),
            const SizedBox(width: 10),
            Expanded(child: _sheetBtn(_busy ? app.tr('Please wait...', 'காத்திருக்கவும்...') : app.tr('Confirm Withdraw', 'உறுதிசெய்'), primary: true, onTap: _busy || _ok != null ? null : _submit)),
          ],
        ),
      ],
    );
  }
}
