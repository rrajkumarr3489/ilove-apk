import 'dart:async';

import 'package:flutter/material.dart';

import 'app_state.dart';
import 'auth/auth_service.dart';
import 'bus/bus_api.dart';
import 'config.dart';
import 'new_header.dart';
import 'theme.dart';

const String _kLastFeedback = 'feedback.last';

/// The five answers: [code, English (saved on the server), Tamil]. Written in simple words for everyone.
const List<List<Object>> _kOptions = [
  [1, 'Very useful - I use it for many things', 'மிகவும் பயனுள்ளது - பல விஷயங்களுக்கு பயன்படுத்துகிறேன்'],
  [2, 'Useful - I got the information I needed', 'பயனுள்ளது - எனக்கு வேண்டிய தகவல் கிடைத்தது'],
  [3, 'A little useful - some things are missing', 'ஓரளவு பயனுள்ளது - சில விஷயங்கள் இல்லை'],
  [4, 'Not useful - I could not find what I wanted', 'பயனில்லை - எனக்கு வேண்டியது கிடைக்கவில்லை'],
  [5, 'Difficult to use - I could not understand it', 'பயன்படுத்த கடினம் - எனக்குப் புரியவில்லை'],
];

/// "Leaving?" bottom sheet shown when the person presses back on the Home screen.
/// It also asks one short question (was the app useful?). Returns 'exit' (leave the app) or null (stay).
Future<String?> showExitSheet(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x590F172A),
    isScrollControlled: true,
    builder: (_) => const _ExitSheet(),
  );
}

class _ExitSheet extends StatefulWidget {
  const _ExitSheet();

  @override
  State<_ExitSheet> createState() => _ExitSheetState();
}

class _ExitSheetState extends State<_ExitSheet> {
  int _sel = 0;
  bool _sending = false;
  final TextEditingController _note = TextEditingController();

  /// Ask again only after 30 days once the person has answered.
  bool get _ask {
    final last = int.tryParse(app.getString(_kLastFeedback) ?? '') ?? 0;
    if (last == 0) return true;
    return DateTime.now().millisecondsSinceEpoch - last > 30 * 24 * 3600 * 1000;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _sendAndExit() async {
    if (_sending) return;
    if (_sel == 0) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(app.tr('Please choose one answer.', 'ஒரு பதிலைத் தேர்ந்தெடுக்கவும்.'))));
      return;
    }
    setState(() => _sending = true);
    final opt = _kOptions[_sel - 1];
    final body = <String, dynamic>{
      'optionCode': _sel,
      'optionText': opt[1],
      'comment': _note.text.trim(),
      'lang': app.lang,
      'deviceId': app.deviceId,
      'appVersion': kAppVersion,
    };
    if (auth.loggedIn) {
      // Logged in: save who it is. Otherwise the server saves it as Guest.
      final u = auth.user;
      final id = int.tryParse((u['userId'] ?? u['id'] ?? '').toString());
      if (id != null) {
        body['userId'] = id;
        body['mobile'] = auth.mobile;
        body['displayName'] = auth.name;
      }
    }
    try {
      await BusApi.post('/feedback', body).timeout(const Duration(seconds: 6));
      await app.setString(_kLastFeedback, DateTime.now().millisecondsSinceEpoch.toString());
    } catch (_) {
      // Never stop the person from leaving because of a network problem.
    }
    if (mounted) Navigator.pop(context, 'exit');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final ask = _ask;
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
            decoration: const BoxDecoration(
              color: kNxBg,
              borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              border: Border(top: BorderSide(color: kNxBorder, width: 1.4)),
              boxShadow: [BoxShadow(color: Color(0x331D5282), blurRadius: 24, offset: Offset(0, -4))],
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: kNxBorder, borderRadius: BorderRadius.circular(3)))),
                    const SizedBox(height: 16),
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFF2B7BAE), Color(0xFF1B4F80)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(Icons.favorite_rounded, color: kNxGold, size: 26),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(app.tr('Leaving already?', 'அதற்குள் கிளம்புகிறீர்களா?'), style: ts(19, weight: FontWeight.w800, color: kNxInk)),
                          const SizedBox(height: 4),
                          Text(
                            ask
                                ? app.tr('Tell us in one tap - it helps us make the app better for our town.', 'ஒரே தொடுதலில் சொல்லுங்கள் - நம் ஊருக்கு ஆப்-ஐ இன்னும் நன்றாக்க உதவும்.')
                                : app.tr('Bus timings, town news and local jobs, all in one app. Come back soon!', 'பேருந்து நேரங்கள், ஊர் செய்திகள், உள்ளூர் வேலைகள் எல்லாமே ஒரே ஆப்-இல். விரைவில் மீண்டும் வாருங்கள்!'),
                            style: ts(14, color: kNxMuted, height: 1.4),
                          ),
                        ]),
                      ),
                    ]),
                    if (ask) ...[
                      const SizedBox(height: 18),
                      Text(app.tr('Was this app useful for you?', 'இந்த ஆப் உங்களுக்கு பயனுள்ளதாக இருந்ததா?'), style: ts(16, weight: FontWeight.w800, color: kNxInk)),
                      const SizedBox(height: 10),
                      for (final o in _kOptions) _option(o[0] as int, app.tr(o[1] as String, o[2] as String)),
                      const SizedBox(height: 6),
                      Container(
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: kNxBorder, width: 1.2)),
                        child: TextField(
                          controller: _note,
                          minLines: 2,
                          maxLines: 3,
                          maxLength: 500,
                          style: ts(15, color: kNxInk),
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            counterText: '',
                            hintText: app.tr('Want to tell us more? (optional)', 'இன்னும் சொல்ல விரும்புகிறீர்களா? (விருப்பம்)'),
                            hintStyle: ts(14.5, color: kNxMuted),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(children: [
                      Expanded(child: _btn(app.tr('Stay', 'இருக்கிறேன்'), primary: false, onTap: () => Navigator.pop(context))),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: _sending
                            ? const SizedBox(height: 50, child: Center(child: CircularProgressIndicator()))
                            : _btn(ask ? app.tr('Send & Exit', 'அனுப்பி வெளியேறு') : app.tr('Exit App', 'வெளியேறு'),
                                primary: true, onTap: ask ? _sendAndExit : () => Navigator.pop(context, 'exit')),
                      ),
                    ]),
                    if (ask)
                      Center(
                        child: TextButton(
                          onPressed: _sending ? null : () => Navigator.pop(context, 'exit'),
                          child: Text(app.tr('Skip and exit', 'தவிர்த்து வெளியேறு'), style: ts(14, weight: FontWeight.w700, color: kNxMuted)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _option(int code, String text) {
    final on = _sel == code;
    return GestureDetector(
      onTap: () => setState(() => _sel = code),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: on ? kNxSoft : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: on ? kNxNavy : kNxBorder, width: on ? 1.8 : 1.2),
        ),
        child: Row(children: [
          Icon(on ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: on ? kNxNavy : kNxMuted, size: 22),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: ts(14.5, weight: on ? FontWeight.w800 : FontWeight.w600, color: kNxInk, height: 1.3))),
        ]),
      ),
    );
  }

  Widget _btn(String label, {required bool primary, required VoidCallback onTap}) {
    return SizedBox(
      height: 50,
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          backgroundColor: primary ? kNxNavy : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: primary ? kNxNavy : kNxBorder, width: 1.4)),
        ),
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(15, weight: FontWeight.w800, color: primary ? Colors.white : kNxNavy)),
      ),
    );
  }
}
