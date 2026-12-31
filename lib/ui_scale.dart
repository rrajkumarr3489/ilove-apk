import 'package:flutter/material.dart';

import 'app_state.dart';
import 'new_header.dart' show kNxNavy, kNxInk, kNxBorder, kNxMuted, kNxSoft, kNxGold;

/// The text size the person chose with the bar at the bottom of every screen. 80% = the app's normal look.
class UiScale extends ChangeNotifier {
  static const String _key = 'ui.textPct';
  static const double minPct = 0.5;
  static const double maxPct = 1.0;
  static const double defaultPct = 0.8;

  double pct = defaultPct;
  bool open = true;
  bool _loaded = false;

  void load() {
    if (_loaded) return;
    _loaded = true;
    try {
      final v = double.tryParse(app.getString(_key) ?? '');
      if (v != null && v >= minPct) pct = v > maxPct ? maxPct : v;
      open = (app.getString('$_key.open') ?? '1') != '0';
    } catch (_) {}
  }

  void setPct(double v) {
    pct = (v * 10).round() / 10; // steps of 10%
    notifyListeners();
    save();
  }

  void save() {
    try {
      app.setString(_key, pct.toString());
    } catch (_) {}
  }

  void toggle() {
    open = !open;
    try {
      app.setString('$_key.open', open ? '1' : '0');
    } catch (_) {}
    notifyListeners();
  }
}

final UiScale uiScale = UiScale();

/// Wraps the whole app: the screen on top, the text-size bar below it. Every screen gets the bar automatically.
class UiScaleHost extends StatelessWidget {
  final Widget child;

  const UiScaleHost({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    uiScale.load();
    return ListenableBuilder(
      listenable: Listenable.merge([uiScale, app]),
      builder: (context, _) {
        final mq = MediaQuery.of(context);
        final sys = mq.textScaler.scale(1.0);
        final base = sys > 1.1 ? 1.1 : sys; // the phone's own font size counts only up to 1.1
        final keyboard = mq.viewInsets.bottom > 0;
        final bottomPad = mq.padding.bottom;
        final screen = MediaQuery(
          data: mq.copyWith(
            textScaler: TextScaler.linear(base * uiScale.pct * app.textScale),
            padding: keyboard ? mq.padding : mq.padding.copyWith(bottom: 0),
          ),
          child: child,
        );
        if (keyboard) return screen;
        return Column(
          children: [
            Expanded(child: screen),
            MediaQuery(
              data: mq.copyWith(textScaler: TextScaler.noScaling),
              child: _Bar(bottomPad: bottomPad),
            ),
          ],
        );
      },
    );
  }
}

/// 50 / 60 / 70 / 80 / 90 / 100 % chips. 80% is the normal size.
class _PctChips extends StatelessWidget {
  const _PctChips();

  @override
  Widget build(BuildContext context) {
    const steps = [50, 60, 70, 80, 90, 100];
    // listens to uiScale itself (this widget is const, so the parent's rebuild would skip it)
    return ListenableBuilder(listenable: uiScale, builder: (context, _) {
    final cur = (uiScale.pct * 100).round();
    return Row(
      children: [
        for (final v in steps)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => uiScale.setPct(v / 100),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 8),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: cur == v ? const LinearGradient(colors: [Color(0xFF2B7BAE), Color(0xFF1B4F80)]) : null,
                    color: cur == v ? null : kNxSoft,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: cur == v ? kNxNavy : (v == 80 ? kNxGold : kNxBorder), width: v == 80 && cur != v ? 1.6 : 1.2),
                    boxShadow: cur == v ? const [BoxShadow(color: Color(0x401D5282), blurRadius: 6, offset: Offset(0, 2))] : null,
                  ),
                  child: Text('$v', style: TextStyle(fontSize: 13.5, fontWeight: cur == v ? FontWeight.w800 : FontWeight.w700, color: cur == v ? Colors.white : kNxNavy, decoration: TextDecoration.none)),
                ),
              ),
            ),
          ),
      ],
    );
    });
  }
}

class _Bar extends StatelessWidget {
  final double bottomPad;

  const _Bar({required this.bottomPad});

  @override
  Widget build(BuildContext context) {
    final ta = app.lang == 'ta';
    final label = ta ? 'எழுத்து அளவு' : 'Text size';
    final pctText = '${(uiScale.pct * 100).round()}%';
    return Material(
      color: Colors.white,
      elevation: 10,
      child: Container(
        padding: EdgeInsets.fromLTRB(14, 0, 8, bottomPad),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: kNxBorder))),
        child: uiScale.open
            ? SizedBox(
                height: 54,
                child: Row(children: [
                  const Icon(Icons.text_fields_rounded, size: 24, color: kNxNavy),
                  const SizedBox(width: 6),
                  const SizedBox(width: 4),
                  const Expanded(child: _PctChips()),
                  const SizedBox(width: 4),
                  IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.keyboard_arrow_down_rounded, color: kNxMuted), onPressed: uiScale.toggle),
                ]),
              )
            : Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: GestureDetector(
                  onTap: uiScale.toggle,
                  child: Container(
                    height: 42,
                    decoration: BoxDecoration(
                      color: kNxSoft,
                      borderRadius: BorderRadius.circular(21),
                      border: Border.all(color: kNxGold, width: 1.6),
                    ),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.text_fields_rounded, size: 21, color: kNxNavy),
                      const SizedBox(width: 8),
                      Text('$label $pctText', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: kNxNavy, decoration: TextDecoration.none)),
                      const SizedBox(width: 4),
                      const Icon(Icons.keyboard_arrow_up_rounded, color: kNxNavy, size: 24),
                    ]),
                  ),
                ),
              ),
      ),
    );
  }
}
