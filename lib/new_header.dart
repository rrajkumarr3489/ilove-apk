import 'package:flutter/material.dart';

import 'app_state.dart';
import 'theme.dart';

/// Look of the new screens (colours shared by all of them).
const Color kNxNavy = Color(0xFF1D5282);
const Color kNxInk = Color(0xFF17375E);
const Color kNxGold = Color(0xFFC8993E);
const Color kNxGoldDark = Color(0xFF9A7424);
const Color kNxSoft = Color(0xFFEAF1FA);
const Color kNxBorder = Color(0xFFD5E1F0);
const Color kNxBg = Color(0xFFF7FAFD);
const Color kNxMuted = Color(0xFF5D6B82);
const Color kNxFade = Color(0x66B8C4D6);

/// EN | தமிழ் switch (soft pill, white selected part).
class NxLangPill extends StatelessWidget {
  const NxLangPill({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final ta = app.lang == 'ta';
        Widget seg(String label, bool on, String code) => GestureDetector(
              onTap: () => app.setLang(code),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                decoration: BoxDecoration(
                  color: on ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: on ? const [BoxShadow(color: Color(0x1A000000), blurRadius: 4, offset: Offset(0, 1))] : null,
                ),
                child: Text(label, style: ts(13, weight: on ? FontWeight.w800 : FontWeight.w600, color: on ? kNxNavy : kMuted, height: 1.1)),
              ),
            );
        return Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: kNxSoft, borderRadius: BorderRadius.circular(20), border: Border.all(color: kNxBorder)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [seg('EN', !ta, 'en'), seg('தமிழ்', ta, 'ta')]),
        );
      },
    );
  }
}

/// Round soft button (back, menu...).
class NxRoundButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const NxRoundButton({super.key, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(color: kNxSoft, shape: BoxShape.circle, border: Border.all(color: kNxBorder)),
        child: Icon(icon, color: kNxInk, size: 22),
      ),
    );
  }
}

/// The bar that stays at the top of a screen: back button, logo, language switch. Only the content below it scrolls.
class NxTopBar extends StatelessWidget {
  final Widget? trailing;
  final bool showBack;

  const NxTopBar({super.key, this.trailing, this.showBack = true});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: kNxBg,
      padding: EdgeInsets.fromLTRB(14, MediaQuery.of(context).padding.top + 8, 14, 8),
      child: Row(
        children: [
          if (showBack) ...[
            NxRoundButton(icon: Icons.arrow_back_rounded, onTap: () => Navigator.maybePop(context)),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Image.asset(
                'assets/icons/home/logo_lockup.png',
                height: 40,
                fit: BoxFit.contain,
                errorBuilder: (c, e, s) => Text('I Love Aruppukottai', style: ts(16, weight: FontWeight.w800, color: kNxInk)),
              ),
            ),
          ),
          trailing ?? const NxLangPill(),
        ],
      ),
    );
  }
}

/// Section heading: small blue-gold bar + title (+ optional link on the right).
class NxSectionHead extends StatelessWidget {
  final String title;
  final double size;
  final String? link;
  final VoidCallback? onLink;
  final EdgeInsets padding;

  const NxSectionHead(this.title, {super.key, this.size = 19, this.link, this.onLink, this.padding = const EdgeInsets.fromLTRB(0, 22, 0, 12)});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Container(
            width: 4,
            height: 24,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kNxNavy, Color(0xFFD9B35A)])),
          ),
          const SizedBox(width: 9),
          Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(size, weight: FontWeight.w800, color: kNxInk))),
          if (link != null) GestureDetector(onTap: onLink, child: Text(link!, style: ts(13, weight: FontWeight.w600, color: kNxNavy))),
        ],
      ),
    );
  }
}

/// A thin line that fades out at both ends.
class NxFadeLine extends StatelessWidget {
  final EdgeInsets margin;

  const NxFadeLine({super.key, this.margin = EdgeInsets.zero});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      margin: margin,
      decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0x00B8C4D6), Color(0x88B8C4D6), Color(0x00B8C4D6)], stops: [0, .5, 1])),
    );
  }
}

/// The big block under the top bar: small gold line of text, big title, one line, place; a 3D picture in a ring on the right.
class NxHero extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String subtitle;
  final String place;
  final String asset;
  final Widget? titleWidget;   // use instead of [title] when the title needs two lines with icons
  final IconData? icon;        // when set, a navy icon tile is shown instead of the asset picture

  const NxHero({super.key, required this.eyebrow, required this.title, required this.subtitle, required this.place, this.asset = '', this.titleWidget, this.icon});

  @override
  Widget build(BuildContext context) {
    final ta = app.lang == 'ta';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(width: 6, height: 6, decoration: const BoxDecoration(color: kNxGold, shape: BoxShape.circle)),
                        const SizedBox(width: 7),
                        Flexible(child: Text(eyebrow, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(ta ? 13 : 13.5, weight: FontWeight.w700, color: kNxGold))),
                      ],
                    ),
                    const SizedBox(height: 8),
                    titleWidget ?? Text(title, maxLines: 2, style: ts(ta ? 27 : 30, weight: FontWeight.w800, color: kNxInk, height: 1.15)),
                    const SizedBox(height: 8),
                    Text(subtitle, maxLines: 2, style: ts(ta ? 13.5 : 14.5, color: kNxMuted, height: 1.3)),
                    if (place.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined, size: 19, color: kNxGold),
                          const SizedBox(width: 6),
                          Flexible(child: Text(place, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(ta ? 14 : 15, weight: FontWeight.w700, color: kNxGoldDark))),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 112,
                child: Column(
                  children: [
                    Container(
                      width: 108,
                      height: 108,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: kNxBorder, width: 1.5),
                        boxShadow: const [BoxShadow(color: Color(0x141D5282), blurRadius: 12, offset: Offset(0, 4))],
                      ),
                      alignment: Alignment.center,
                      child: icon != null
                          ? Container(
                              width: 80,
                              height: 80,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(24),
                                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2B7BAE), Color(0xFF1B4F80)]),
                              ),
                              child: Icon(icon, size: 44, color: const Color(0xFFF2C766)),
                            )
                          : Image.asset('assets/icons/home/$asset.webp', width: 80, height: 80, fit: BoxFit.contain, errorBuilder: (c, e, s) => const SizedBox()),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kNxGold, width: 1.5))),
                        for (var i = 0; i < 7; i++) Container(width: 6, height: 2, color: kNxGold),
                        Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: kNxGold, width: 1.5))),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Stack(
            children: [
              Container(height: 1.5, color: kNxBorder),
              Container(height: 2, width: 90, decoration: const BoxDecoration(gradient: LinearGradient(colors: [kNxNavy, Color(0xFFD9B35A)]))),
            ],
          ),
        ],
      ),
    );
  }
}

/// A row of a list: soft square icon, title, gold arrow; a faint line under it.
class NxLinkRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool last;
  final String? badge;

  const NxLinkRow({super.key, required this.icon, required this.label, required this.onTap, this.last = false, this.badge});

  @override
  Widget build(BuildContext context) {
    final ta = app.lang == 'ta';
    return InkWell(
      onTap: onTap,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 4),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(color: kNxSoft, borderRadius: BorderRadius.circular(14)),
                  child: Icon(icon, color: kNxNavy, size: 25),
                ),
                const SizedBox(width: 14),
                Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(ta ? 16 : 17, weight: FontWeight.w700, color: kNxInk))),
                if (badge != null)
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: kRed, borderRadius: BorderRadius.circular(10)),
                    child: Text(badge!, style: ts(11, weight: FontWeight.w800, color: Colors.white, height: 1.2)),
                  ),
                const Icon(Icons.chevron_right_rounded, color: kNxGold, size: 26),
              ],
            ),
          ),
          if (!last) const NxFadeLine(margin: EdgeInsets.only(left: 64, right: 6)),
        ],
      ),
    );
  }
}

/// Small round-cornered choice (for example "From now" / "Whole day").
class NxChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const NxChip(this.label, {super.key, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? kNxSoft : Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: selected ? kNxNavy.withAlpha(90) : kNxBorder, width: 1.5),
        ),
        child: Text(label, style: ts(app.lang == 'ta' ? 16 : 17, weight: selected ? FontWeight.w800 : FontWeight.w600, color: kNxNavy)),
      ),
    );
  }
}

/// The big blue button (gold icon, white text).
class NxButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback onTap;

  const NxButton(this.label, {super.key, this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Ink(
        height: 60,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(colors: [Color(0xFF2B7BAE), Color(0xFF1B4F80)]),
          boxShadow: const [BoxShadow(color: Color(0x401D5282), blurRadius: 12, offset: Offset(0, 5))],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, color: const Color(0xFFFFD275), size: 28), const SizedBox(width: 10)],
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(app.lang == 'ta' ? 19 : 20, weight: FontWeight.w800, color: Colors.white))),
            ],
          ),
        ),
      ),
    );
  }
}
