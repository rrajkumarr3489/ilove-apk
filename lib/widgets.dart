import 'package:flutter/material.dart';

import 'app_state.dart';
import 'new_header.dart';
import 'theme.dart';

class FieldSpec {
  final String label;
  final String initial;
  final bool obscure;
  final TextInputType keyboard;

  const FieldSpec(this.label,
      {this.initial = '', this.obscure = false, this.keyboard = TextInputType.text});
}

/// A small dialog with one or more text fields. Returns the typed values, or null when cancelled.
Future<List<String>?> showFieldsDialog(
  BuildContext context, {
  required String title,
  required List<FieldSpec> fields,
  required String okLabel,
  String? note,
}) {
  return showDialog<List<String>>(
    context: context,
    builder: (ctx) => _FieldsDialog(title: title, fields: fields, okLabel: okLabel, note: note),
  );
}

class _FieldsDialog extends StatefulWidget {
  final String title;
  final List<FieldSpec> fields;
  final String okLabel;
  final String? note;

  const _FieldsDialog(
      {required this.title, required this.fields, required this.okLabel, this.note});

  @override
  State<_FieldsDialog> createState() => _FieldsDialogState();
}

class _FieldsDialogState extends State<_FieldsDialog> {
  late final List<TextEditingController> _c;

  @override
  void initState() {
    super.initState();
    _c = [for (final f in widget.fields) TextEditingController(text: f.initial)];
  }

  @override
  void dispose() {
    for (final c in _c) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _NxDialog(
      title: widget.title,
      okLabel: widget.okLabel,
      onOk: () => Navigator.pop(context, [for (final c in _c) c.text.trim()]),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.note != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(widget.note!, style: ts(13.5, color: kNxMuted, height: 1.4)),
              ),
            for (var i = 0; i < widget.fields.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextField(
                  controller: _c[i],
                  obscureText: widget.fields[i].obscure,
                  keyboardType: widget.fields[i].keyboard,
                  style: ts(15.5, color: kNxInk),
                  decoration: InputDecoration(
                    labelText: widget.fields[i].label,
                    labelStyle: ts(14, color: kNxMuted),
                    filled: true,
                    fillColor: kNxBg,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: kNxBorder, width: 1.4)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: kNxBorder, width: 1.4)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: kNxNavy, width: 1.8)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Common Nx popup: title, content, outlined Cancel + blue gradient OK.
class _NxDialog extends StatelessWidget {
  final String title;
  final Widget child;
  final String okLabel;
  final VoidCallback onOk;
  final VoidCallback? onCancel;

  const _NxDialog({required this.title, required this.child, required this.okLabel, required this.onOk, this.onCancel});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26), side: const BorderSide(color: kNxBorder, width: 1.4)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: ts(20, weight: FontWeight.w800, color: kNxInk, height: 1.25)),
            const SizedBox(height: 4),
            Container(width: 56, height: 3, margin: const EdgeInsets.only(bottom: 14), decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), gradient: const LinearGradient(colors: [kNxNavy, Color(0xFFD9B35A)]))),
            Flexible(child: child),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: onCancel ?? () => Navigator.pop(context),
                    child: Container(
                      height: 50,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: kNxBorder, width: 1.6)),
                      child: Text(app.tr('Cancel', 'ரத்து'), style: ts(16, weight: FontWeight.w700, color: kNxNavy)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GestureDetector(
                    onTap: onOk,
                    child: Container(
                      height: 50,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        gradient: const LinearGradient(colors: [Color(0xFF2B7BAE), Color(0xFF1B4F80)]),
                        boxShadow: const [BoxShadow(color: Color(0x401D5282), blurRadius: 10, offset: Offset(0, 4))],
                      ),
                      child: Text(okLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(16, weight: FontWeight.w800, color: Colors.white)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<bool> confirmDialog(BuildContext context, String title, String message,
    {String? okLabel}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => _NxDialog(
      title: title,
      okLabel: okLabel ?? app.tr('OK', 'சரி'),
      onOk: () => Navigator.pop(ctx, true),
      onCancel: () => Navigator.pop(ctx, false),
      child: Text(message, style: ts(14.5, color: kNxMuted, height: 1.45)),
    ),
  );
  return r == true;
}

/// தமிழ் | English switch.
class LangToggle extends StatelessWidget {
  final bool onDark;

  const LangToggle({super.key, this.onDark = false});

  @override
  Widget build(BuildContext context) {
    // Listens to the language itself, so the highlighted choice always follows it
    // (a const LangToggle placed in a screen is not rebuilt by that screen).
    return ListenableBuilder(listenable: app, builder: (context, _) => _build(context));
  }

  Widget _build(BuildContext context) {
    Widget chip(String code, String label) {
      final sel = app.lang == code;
      return GestureDetector(
        onTap: () => app.setLang(code),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: sel ? (onDark ? Colors.white : kNxNavy) : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: ts(13,
                weight: FontWeight.w700,
                color: sel ? (onDark ? kNxNavy : Colors.white) : (onDark ? Colors.white : kNxMuted)),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        border: Border.all(color: onDark ? Colors.white54 : kNxBorder),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        chip('ta', 'தமிழ்'),
        chip('en', 'English'),
      ]),
    );
  }
}

/// "I ❤ APK" logo text used on the login and home screens.
class BrandMark extends StatelessWidget {
  final double size;
  final bool onDark;

  const BrandMark({super.key, this.size = 34, this.onDark = false});

  @override
  Widget build(BuildContext context) {
    // The real logo (small PNG inside the app). If it cannot be loaded, the text version is shown.
    return Image.asset(
      onDark ? 'assets/logo_white.png' : 'assets/logo.png',
      height: size * 1.9,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stack) => Text.rich(
        TextSpan(
          style: TextStyle(fontSize: size, fontWeight: FontWeight.w900, height: 1.1),
          children: [
            TextSpan(text: 'I ', style: TextStyle(color: onDark ? Colors.white : kBrand)),
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Icon(Icons.favorite_rounded, color: kRose, size: size * 0.9),
            ),
            TextSpan(text: ' APK', style: TextStyle(color: onDark ? Colors.white : kNavy)),
          ],
        ),
      ),
    );
  }
}
