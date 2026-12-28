import 'package:flutter/material.dart';

import 'theme.dart';
import 'theme_color.dart';

/// The opening screen: the "I ♥ APK" logo pops in, the heart beats, and the app opens after about 3 seconds.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late final AnimationController _in;
  late final AnimationController _beat;

  @override
  void initState() {
    super.initState();
    _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
    _beat = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700))..repeat();
  }

  @override
  void dispose() {
    _in.dispose();
    _beat.dispose();
    super.dispose();
  }

  /// The blue icon with the gold heart; only the heart beats ("lub-dub"), softly.
  Widget _logoIcon(double size) {
    final scale = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.14).chain(CurveTween(curve: Curves.easeOut)), weight: 12),
      TweenSequenceItem(tween: Tween(begin: 1.14, end: 1.0).chain(CurveTween(curve: Curves.easeIn)), weight: 12),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.09).chain(CurveTween(curve: Curves.easeOut)), weight: 10),
      TweenSequenceItem(tween: Tween(begin: 1.09, end: 1.0).chain(CurveTween(curve: Curves.easeIn)), weight: 12),
      TweenSequenceItem(tween: ConstantTween(1.0), weight: 54),
    ]).animate(_beat);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/icons/home/logo_icon_base.png', fit: BoxFit.contain, errorBuilder: (c, e, s) => Container(decoration: BoxDecoration(color: brandNow, borderRadius: BorderRadius.circular(size * 0.23)))),
          ScaleTransition(
            scale: scale,
            child: Image.asset('assets/icons/home/logo_heart.png', fit: BoxFit.contain, errorBuilder: (c, e, s) => Icon(Icons.favorite_border_rounded, color: const Color(0xFFFFD275), size: size * 0.5)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final size = (w * 0.38).clamp(120.0, 180.0);   // size of the blue icon
    final pop = CurvedAnimation(parent: _in, curve: Curves.easeOutBack);
    final fade = CurvedAnimation(parent: _in, curve: const Interval(0.0, 0.6, curve: Curves.easeOut));
    final tag = CurvedAnimation(parent: _in, curve: const Interval(0.5, 1.0, curve: Curves.easeOut));
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FadeTransition(
              opacity: fade,
              child: ScaleTransition(scale: Tween<double>(begin: 0.6, end: 1.0).animate(pop), child: _logoIcon(size)),
            ),
            const SizedBox(height: 26),
            FadeTransition(
              opacity: tag,
              child: SlideTransition(
                position: Tween<Offset>(begin: const Offset(0, 0.4), end: Offset.zero).animate(tag),
                child: Column(
                  children: [
                    Text('நம் அருப்புக்கோட்டை', style: ts(20, weight: FontWeight.w800, color: brandNow)),
                    const SizedBox(height: 4),
                    Text('I Love Aruppukottai', style: ts(14, weight: FontWeight.w600, color: kMuted)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
