import 'package:flutter/foundation.dart';

import '../auth/auth_service.dart';
import '../bus/bus_api.dart';

double wNum(dynamic v) => v is num ? v.toDouble() : (double.tryParse('${v ?? ''}') ?? 0);
String wStr(dynamic v) => (v ?? '').toString();
String wMoney(num v) => '₹ ${v.toStringAsFixed(2)}';

/// The signed-in user's wallet. One copy is shared by the Me screen card and the My Wallet screen.
class WalletStore extends ChangeNotifier {
  double balance = 0;
  double withdrawable = 0; // only the money the user added himself (Razorpay); rewards / offers are for use in the app
  double earned = 0;
  double withdrawn = 0;
  double pending = 0;
  List<Map<String, dynamic>> txns = [];
  Map<String, String> settings = {};
  bool loading = false;
  bool loaded = false;
  String? error;
  bool hidden = false; // the eye button

  void toggleHidden() {
    hidden = !hidden;
    notifyListeners();
  }

  double _setting(String k, double d) => double.tryParse(settings[k] ?? '') ?? d;
  bool get enabled => (settings['Wallet.Enabled'] ?? '1') == '1';
  double get minAdd => _setting('Wallet.MinAdd', 10);
  double get maxAdd => _setting('Wallet.MaxAdd', 10000);
  double get minWithdraw => _setting('Wallet.MinWithdraw', 50);
  double get maxWithdraw => _setting('Wallet.MaxWithdraw', 5000);

  void clear() {
    balance = withdrawable = earned = withdrawn = pending = 0;
    txns = [];
    loaded = false;
    error = null;
    notifyListeners();
  }

  /// Reads the wallet from the server. Quietly does nothing when nobody is logged in.
  Future<void> load() async {
    if (!auth.loggedIn) {
      if (loaded) clear();
      return;
    }
    if (loading) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final r = await BusApi.get('/wallet');
      if (r is Map) {
        final s = r['summary'];
        if (s is Map) {
          balance = wNum(s['balance']);
          withdrawable = wNum(s['withdrawable']);
          earned = wNum(s['totalEarned']);
          withdrawn = wNum(s['totalWithdrawn']);
          pending = wNum(s['pendingWithdraw']);
        }
        final st = r['settings'];
        settings = st is Map ? {for (final e in st.entries) '${e.key}': '${e.value}'} : <String, String>{};
        txns = [for (final x in (r['txns'] as List<dynamic>? ?? const <dynamic>[])) if (x is Map) Map<String, dynamic>.from(x)];
        loaded = true;
      }
    } catch (e) {
      error = BusApi.friendly(e);
    }
    loading = false;
    notifyListeners();
  }
}

final WalletStore wallet = WalletStore();
