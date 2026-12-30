import 'package:flutter/material.dart';

import '../app_state.dart';
import '../brand_logo.dart';
import '../bus/bus_api.dart';
import '../new_header.dart';
import '../theme.dart';
import '../widgets.dart';
import 'auth_service.dart';

/// Login and Register on one screen. Opened on top of the current screen; closes with
/// `true` after a successful login/registration so the caller can carry on where it was.
class AuthScreen extends StatefulWidget {
  final bool startRegister;

  const AuthScreen({super.key, this.startRegister = false});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _mobile = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  late bool _register = widget.startRegister;
  bool _busy = false;
  bool _hide = true;
  String? _error;

  @override
  void dispose() {
    _mobile.dispose();
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    _pass2.dispose();
    super.dispose();
  }

  String _digits(String s) {
    final b = StringBuffer();
    for (final c in s.runes) {
      if (c >= 48 && c <= 57) b.writeCharCode(c);
    }
    var d = b.toString();
    if (d.length == 12 && d.startsWith('91')) d = d.substring(2);
    if (d.length == 11 && d.startsWith('0')) d = d.substring(1);
    return d;
  }

  String? _validate() {
    final m = _digits(_mobile.text);
    if (m.length != 10 || !'6789'.contains(m[0])) {
      return app.tr('Enter a valid 10-digit mobile number.',
          'சரியான 10 இலக்க மொபைல் எண்ணை உள்ளிடவும்.');
    }
    if (_register && _name.text.trim().length < 2) {
      return app.tr('Enter your name.', 'உங்கள் பெயரை உள்ளிடவும்.');
    }
    if (_pass.text.length < 6) {
      return app.tr('Password must be at least 6 characters.',
          'கடவுச்சொல் குறைந்தது 6 எழுத்துகள் இருக்க வேண்டும்.');
    }
    if (_register && _pass.text != _pass2.text) {
      return app.tr('The two passwords do not match.', 'இரண்டு கடவுச்சொற்களும் பொருந்தவில்லை.');
    }
    if (!app.serverConfigured) {
      return app.tr('Set the server address first (link at the bottom).',
          'முதலில் சர்வர் முகவரியை அமைக்கவும் (கீழே உள்ள இணைப்பு).');
    }
    return null;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final problem = _validate();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final m = _digits(_mobile.text);
      if (_register) {
        await auth.register(
            mobile: m, name: _name.text.trim(), password: _pass.text, email: _email.text.trim());
      } else {
        await auth.login(m, _pass.text);
      }
      if (mounted) Navigator.pop(context, true);
      return;
    } catch (e) {
      if (mounted) setState(() => _error = BusApi.friendly(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _serverDialog() async {
    final r = await showFieldsDialog(
      context,
      title: app.tr('Server address', 'சர்வர் முகவரி'),
      note: app.tr('Example: https://api.yoursite.com', 'எ.கா: https://api.yoursite.com'),
      fields: [FieldSpec(app.tr('Address', 'முகவரி'), initial: app.serverText, keyboard: TextInputType.url)],
      okLabel: app.tr('Save', 'சேமி'),
    );
    if (r == null) return;
    await app.setServer(r[0]);
    if (mounted) setState(() => _error = null);
  }

  void _forgot() {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26), side: const BorderSide(color: kNxBorder, width: 1.4)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(app.tr('Forgot password?', 'கடவுச்சொல் மறந்துவிட்டதா?'), style: ts(20, weight: FontWeight.w800, color: kNxInk)),
              const SizedBox(height: 10),
              Text(
                app.tr('Please contact the I Love APK team. They will reset your password after checking your mobile number.',
                    'I Love APK குழுவைத் தொடர்பு கொள்ளுங்கள். உங்கள் மொபைல் எண்ணைச் சரிபார்த்து கடவுச்சொல்லை மாற்றித் தருவார்கள்.'),
                style: ts(14.5, color: kNxMuted, height: 1.45),
              ),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: () => Navigator.pop(ctx),
                child: Container(
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: const LinearGradient(colors: [Color(0xFF2B7BAE), Color(0xFF1B4F80)])),
                  child: Text(app.tr('OK', 'சரி'), style: ts(16, weight: FontWeight.w800, color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const _grad = LinearGradient(colors: [Color(0xFF2B7BAE), Color(0xFF1B4F80)]);

  /// Label above, white rounded box with an icon inside.
  Widget _field(String label, TextEditingController c,
      {required IconData icon,
      required String hint,
      TextInputType? keyboard,
      TextCapitalization caps = TextCapitalization.none,
      bool obscure = false,
      int? maxLength,
      Widget? suffix,
      Widget? prefixExtra}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: ts(14.5, weight: FontWeight.w700, color: kNxInk)),
          const SizedBox(height: 7),
          Container(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kNxBorder, width: 1.5)),
            child: Row(
              children: [
                Padding(padding: const EdgeInsets.only(left: 16, right: 12), child: Icon(icon, size: 22, color: kNxNavy)),
                if (prefixExtra != null) prefixExtra,
                Expanded(
                  child: TextField(
                    controller: c,
                    keyboardType: keyboard,
                    textCapitalization: caps,
                    obscureText: obscure,
                    maxLength: maxLength,
                    style: ts(16, color: kNxInk),
                    decoration: InputDecoration(
                      hintText: hint,
                      hintStyle: ts(15, color: const Color(0xFF8E9BB0)),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      counterText: '',
                      contentPadding: const EdgeInsets.symmetric(vertical: 17),
                    ),
                  ),
                ),
                if (suffix != null) suffix,
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tab(String label, IconData icon, bool on, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _busy ? null : onTap,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 20, color: on ? kNxNavy : kNxMuted),
                  const SizedBox(width: 8),
                  Text(label, style: ts(16.5, weight: on ? FontWeight.w800 : FontWeight.w600, color: on ? kNxNavy : kNxMuted)),
                ],
              ),
            ),
            Container(height: 3.5, decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), gradient: on ? const LinearGradient(colors: [kNxNavy, Color(0xFFD9B35A)]) : null, color: on ? null : kNxBorder)),
          ],
        ),
      ),
    );
  }

  Widget _primary(String label) {
    return Material(
      color: Colors.transparent,
      child: Ink(
        height: 58,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: _grad,
          boxShadow: const [BoxShadow(color: Color(0x401D5282), blurRadius: 12, offset: Offset(0, 5))],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: _busy ? null : _submit,
          child: Center(
            child: _busy
                ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.6, color: Colors.white))
                : Text(label, style: ts(19, weight: FontWeight.w800, color: Colors.white)),
          ),
        ),
      ),
    );
  }

  Widget _guest() {
    return Material(
      color: Colors.transparent,
      child: Ink(
        height: 56,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: kNxBorder, width: 1.5)),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: _busy ? null : () => Navigator.pop(context, false),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.near_me_outlined, size: 21, color: kNxNavy),
              const SizedBox(width: 10),
              Text(app.tr('Continue as guest', 'விருந்தினராகத் தொடர்க'), style: ts(16.5, weight: FontWeight.w700, color: kNxNavy)),
            ],
          ),
        ),
      ),
    );
  }

  void _setRegister(bool v) {
    if (_register == v) return;
    setState(() {
      _register = v;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    // rebuild when the language changes (the toggle at the top)
    return ListenableBuilder(listenable: app, builder: (context, _) => _page(context));
  }

  Widget _page(BuildContext context) {
    final ta = app.lang == 'ta';
    return Scaffold(
      backgroundColor: kNxBg,
      body: Column(
        children: [
          Container(
            color: kNxBg,
            padding: EdgeInsets.fromLTRB(14, MediaQuery.of(context).padding.top + 8, 14, 8),
            child: Row(
              children: [
                NxRoundButton(icon: Icons.close_rounded, onTap: () => Navigator.pop(context, false)),
                const Spacer(),
                Text(app.tr('YOUR ACCOUNT', 'உங்கள் கணக்கு'), style: ts(13, weight: FontWeight.w700, color: kNxGold)),
                const Spacer(),
                const NxLangPill(),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
              children: [
                Row(
                  children: [
                    Image.asset('assets/icons/home/logo_lockup.png', height: 78, fit: BoxFit.contain, errorBuilder: (c, e, s) => const BrandLogo(height: 62)),
                  ],
                ),
                const SizedBox(height: 4),
                Text('நம் ஊர் • நம் மக்கள் • நம் ஆப்', style: ts(ta ? 13 : 13.5, color: kNxMuted)),
                const SizedBox(height: 12),
                Row(children: [
                  _tab(app.tr('Login', 'உள்நுழை'), Icons.lock_outline_rounded, !_register, () => _setRegister(false)),
                  _tab(app.tr('Register', 'பதிவு'), Icons.person_add_alt_outlined, _register, () => _setRegister(true)),
                ]),
                const SizedBox(height: 24),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  alignment: Alignment.topCenter,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _register ? app.tr('Create your account', 'புதிய கணக்கை உருவாக்குங்கள்') : app.tr('Welcome back', 'மீண்டும் வருக'),
                        style: ts(ta ? 25 : 28, weight: FontWeight.w800, color: kNxInk, height: 1.2),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _register
                            ? app.tr('Register once. You stay logged in on this phone.', 'ஒரு முறை பதிவு செய்யுங்கள். இந்த போனில் தொடர்ந்து உள்நுழைந்தபடியே இருப்பீர்கள்.')
                            : app.tr('Login with your mobile number.', 'மொபைல் எண்ணுடன் உள்நுழையுங்கள்.'),
                        style: ts(14, color: kNxMuted, height: 1.4),
                      ),
                      const SizedBox(height: 20),
                      if (_register)
                        _field(app.tr('Your name', 'உங்கள் பெயர்'), _name, icon: Icons.person_outline_rounded, hint: app.tr('Your name', 'உங்கள் பெயர்'), caps: TextCapitalization.words),
                      _field(
                        app.tr('Mobile number', 'மொபைல் எண்'),
                        _mobile,
                        icon: Icons.smartphone_rounded,
                        hint: app.tr('Enter 10-digit number', '10 இலக்க எண்ணை உள்ளிடவும்'),
                        keyboard: TextInputType.phone,
                        maxLength: 14,
                        prefixExtra: Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Text('+91', style: ts(15.5, weight: FontWeight.w800, color: kNxInk)),
                            const SizedBox(width: 10),
                            Container(width: 1, height: 22, color: kNxBorder),
                          ]),
                        ),
                      ),
                      if (_register)
                        _field(app.tr('E-mail (optional)', 'மின்னஞ்சல் (விருப்பம்)'), _email,
                            icon: Icons.mail_outline_rounded, hint: 'name@example.com', keyboard: TextInputType.emailAddress),
                      _field(
                        app.tr('Password', 'கடவுச்சொல்'),
                        _pass,
                        icon: Icons.lock_outline_rounded,
                        hint: app.tr('Enter your password', 'கடவுச்சொல்லை உள்ளிடவும்'),
                        obscure: _hide,
                        suffix: GestureDetector(
                          onTap: () => setState(() => _hide = !_hide),
                          behavior: HitTestBehavior.opaque,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            child: Text(_hide ? app.tr('Show', 'காட்டு') : app.tr('Hide', 'மறை'), style: ts(14.5, weight: FontWeight.w700, color: kNxNavy)),
                          ),
                        ),
                      ),
                      if (_register)
                        _field(app.tr('Confirm password', 'கடவுச்சொல்லை உறுதிசெய்'), _pass2,
                            icon: Icons.verified_user_outlined, hint: app.tr('Re-enter your password', 'மீண்டும் உள்ளிடவும்'), obscure: _hide),
                      if (_error != null) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: kRed.withAlpha(18), borderRadius: BorderRadius.circular(16)),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.error_rounded, color: kRed, size: 20),
                              const SizedBox(width: 8),
                              Expanded(child: Text(_error!, style: ts(13.5, color: kRed, height: 1.35))),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      _primary(_register ? app.tr('Register', 'பதிவு செய்') : app.tr('Login', 'உள்நுழை')),
                      if (!_register)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _forgot,
                            child: Text(app.tr('Forgot password?', 'கடவுச்சொல் மறந்துவிட்டதா?'), style: ts(14.5, weight: FontWeight.w700, color: kNxNavy)),
                          ),
                        )
                      else
                        const SizedBox(height: 10),
                      Row(children: [
                        const Expanded(child: Divider(color: kNxBorder)),
                        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text(app.tr('or', 'அல்லது'), style: ts(13, color: kNxMuted))),
                        const Expanded(child: Divider(color: kNxBorder)),
                      ]),
                      const SizedBox(height: 14),
                      _guest(),
                      const SizedBox(height: 10),
                      Center(
                        child: TextButton(
                          onPressed: _serverDialog,
                          child: Text(app.tr('Server address', 'சர்வர் முகவரி'), style: ts(14, weight: FontWeight.w600, color: kNxMuted)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
