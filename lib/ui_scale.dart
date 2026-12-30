import 'package:flutter/material.dart';

import 'app_state.dart';
import 'new_header.dart' show kNxNavy, kNxInk, kNxBorder, kNxMuted, kNxSoft, kNxGold;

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

/// A slider drawn by hand (no Material slider, so it always shows, even above the Navigator).
class _PctSlider extends StatelessWidget {
  const _PctSlider();

  void _set(double dx, double w) {
    const pad = 14.0;
    final t = ((dx - pad) / (w - pad * 2)).clamp(0.0, 1.0);
    uiScale.setPct(UiScale.minPct + t * (UiScale.maxPct - UiScale.minPct));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      const pad = 14.0;
      final t = (uiScale.pct - UiScale.minPct) / (UiScale.maxPct - UiScale.minPct);
      final x = pad + t * (w - pad * 2);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => _set(d.localPosition.dx, w),
        onTapUp: (_) => uiScale.save(),
        onHorizontalDragUpdate: (d) => _set(d.localPosition.dx, w),
        onHorizontalDragEnd: (_) => uiScale.save(),
        child: SizedBox(
          height: 46,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Positioned(left: pad, right: pad, child: Container(height: 6, decoration: BoxDecoration(color: kNxBorder, borderRadius: BorderRadius.circular(3)))),
              Positioned(left: pad, width: x - pad, child: Container(height: 6, decoration: BoxDecoration(color: kNxNavy, borderRadius: BorderRadius.circular(3)))),
              Positioned(
                left: x - 12,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: kNxNavy, width: 3), boxShadow: const [BoxShadow(color: Color(0x331D5282), blurRadius: 6, offset: Offset(0, 2))]),
                ),
              ),
            ],
          ),
        ),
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
                height: 52,
                child: Row(children: [
                  const Icon(Icons.text_fields_rounded, size: 22, color: kNxNavy),
                  const SizedBox(width: 8),
                  Text(label, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: kNxInk, decoration: TextDecoration.none)),
                  const Expanded(child: _PctSlider()),
                  SizedBox(width: 46, child: Text(pctText, textAlign: TextAlign.right, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: kNxNavy, decoration: TextDecoration.none))),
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
