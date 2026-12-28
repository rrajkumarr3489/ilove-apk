import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// The top banner of the home screen as a video: loads from the server, no sound, plays again and again.
/// While it loads (or if it cannot be loaded: no internet, file missing) [fallback] is shown instead.
class HomeVideoBanner extends StatefulWidget {
  final String? url;
  final double height;
  final double radius;
  final Widget fallback;

  const HomeVideoBanner({super.key, required this.url, required this.height, required this.fallback, this.radius = 18});

  @override
  State<HomeVideoBanner> createState() => _HomeVideoBannerState();
}

class _HomeVideoBannerState extends State<HomeVideoBanner> with WidgetsBindingObserver {
  VideoPlayerController? _c;
  bool _ready = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void didUpdateWidget(covariant HomeVideoBanner old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) {
      _stop();
      _start();
    }
  }

  Future<void> _start() async {
    final u = widget.url;
    if (u == null || u.isEmpty) return;
    final c = VideoPlayerController.networkUrl(Uri.parse(u), videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true));
    _c = c;
    _ready = false;
    _failed = false;
    try {
      await c.initialize();
      if (!mounted || _c != c) {
        await c.dispose();
        return;
      }
      await c.setLooping(true);
      await c.setVolume(0);
      await c.play();
      setState(() => _ready = true);
    } catch (_) {
      if (mounted && _c == c) setState(() => _failed = true);
    }
  }

  void _stop() {
    final c = _c;
    _c = null;
    _ready = false;
    _failed = false;
    c?.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = _c;
    if (c == null || !_ready) return;
    if (state == AppLifecycleState.resumed) {
      c.play();
    } else if (state == AppLifecycleState.paused) {
      c.pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final show = _ready && !_failed && c != null && c.value.isInitialized && !c.value.hasError;
    return SizedBox(
      height: widget.height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.fallback,
          if (show)
            ClipRRect(
              borderRadius: BorderRadius.circular(widget.radius),
              child: FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c)),
              ),
            ),
        ],
      ),
    );
  }
}
