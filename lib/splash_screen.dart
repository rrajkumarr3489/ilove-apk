import 'package:flutter/material.dart';

import 'theme.dart';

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

  /// The app logo, same picture as the phone icon: bright blue tile, "I", a gold heart that beats softly, "APK".
  Widget _logoIcon(double size) {
    final scale = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.14).chain(CurveTween(curve: Curves.easeOut)), weight: 12),
      TweenSequenceItem(tween: Tween(begin: 1.14, end: 1.0).chain(CurveTween(curve: Curves.easeIn)), weight: 12),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.09).chain(CurveTween(curve: Curves.easeOut)), weight: 10),
      TweenSequenceItem(tween: Tween(begin: 1.09, end: 1.0).chain(CurveTween(curve: Curves.easeIn)), weight: 12),
      TweenSequenceItem(tween: ConstantTween(1.0), weight: 54),
    ]).animate(_beat);
    final heart = size * 0.34;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF4AA3E0), Color(0xFF1F5F9E)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(size * 0.23),
        boxShadow: const [BoxShadow(color: Color(0x4D1D5282), blurRadius: 26, offset: Offset(0, 12))],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text('I', style: ts(size * 0.30, weight: FontWeight.w900, color: Colors.white, height: 1.0)),
              SizedBox(width: size * 0.05),
              ScaleTransition(
                scale: scale,
                child: SizedBox(
                  width: heart * 1.12,
                  height: heart * 1.12,
                  child: Stack(alignment: Alignment.center, children: [
                    Icon(Icons.favorite_rounded, color: Colors.white, size: heart * 1.12),
                    ShaderMask(
                      shaderCallback: (r) => const LinearGradient(colors: [Color(0xFFFFE28C), Color(0xFFEEA830)], begin: Alignment.topLeft, end: Alignment.bottomRight).createShader(r),
                      blendMode: BlendMode.srcIn,
                      child: Icon(Icons.favorite_rounded, color: Colors.white, size: heart),
                    ),
                  ]),
                ),
              ),
            ],
          ),
          SizedBox(height: size * 0.02),
          Text('APK', style: ts(size * 0.30, weight: FontWeight.w900, color: Colors.white, height: 1.0)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final size = (w * 0.5).clamp(160.0, 230.0);   // size of the blue icon
    final pop = CurvedAnimation(parent: _in, curve: Curves.easeOutBack);
    final fade = CurvedAnimation(parent: _in, curve: const Interval(0.0, 0.6, curve: Curves.easeOut));
    final tag = CurvedAnimation(parent: _in, curve: const Interval(0.5, 1.0, curve: Curves.easeOut));
    return Scaffold(
      backgroundColor: const Color(0xFFF7FAFD),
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
                    Text('நம் அருப்புக்கோட்டை', style: ts(22, weight: FontWeight.w800, color: const Color(0xFF17375E))),
                    const SizedBox(height: 4),
                    Text('I Love Aruppukottai', style: ts(15, weight: FontWeight.w700, color: const Color(0xFFC8993E))),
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
