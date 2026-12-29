import 'package:flutter/material.dart';

import 'app_state.dart';
import 'new_header.dart' show kNxNavy, kNxInk, kNxBorder, kNxMuted;

/// The text size the person chose with the bar at the bottom of every screen. 80% = the app's normal look.
class UiScale extends ChangeNotifier {
  static const String _key = 'ui.textPct';
  static const double minPct = 0.5;
  static const double maxPct = 1.2;
  static const double defaultPct = 0.8;

  double pct = defaultPct;
  bool open = true;
  bool _loaded = false;

  void load() {
    if (_loaded) return;
    _loaded = true;
    try {
      final v = double.tryParse(app.getString(_key) ?? '');
      if (v != null && v >= minPct && v <= maxPct) pct = v;
      open = (app.getString('$_key.open') ?? '1') != '0';
    } catch (_) {}
  }

  void setPct(double v) {
    pct = (v * 20).round() / 20; // steps of 5%
    notifyListeners();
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
                height: 50,
                child: Row(children: [
                  const Icon(Icons.text_fields_rounded, size: 22, color: kNxNavy),
                  const SizedBox(width: 8),
                  Text(label, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: kNxInk)),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(trackHeight: 4, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9), overlayShape: const RoundSliderOverlayShape(overlayRadius: 18), showValueIndicator: ShowValueIndicator.never),
                      child: Slider(
                        value: uiScale.pct,
                        min: UiScale.minPct,
                        max: UiScale.maxPct,
                        divisions: 14,
                        activeColor: kNxNavy,
                        inactiveColor: kNxBorder,
                        onChanged: uiScale.setPct,
                        onChangeEnd: (_) => uiScale.save(),
                      ),
                    ),
                  ),
                  SizedBox(width: 44, child: Text(pctText, textAlign: TextAlign.right, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: kNxNavy))),
                  IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.keyboard_arrow_down_rounded, color: kNxMuted), onPressed: uiScale.toggle),
                ]),
              )
            : SizedBox(
                height: 34,
                child: InkWell(
                  onTap: uiScale.toggle,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.text_fields_rounded, size: 18, color: kNxNavy),
                    const SizedBox(width: 6),
                    Text('$label $pctText', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: kNxMuted)),
                    const Icon(Icons.keyboard_arrow_up_rounded, color: kNxMuted, size: 20),
                  ]),
                ),
              ),
      ),
    );
  }
}
