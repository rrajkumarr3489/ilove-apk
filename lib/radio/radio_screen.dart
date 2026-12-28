import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../bus/bus_repo.dart';
import '../new_header.dart';
import '../theme.dart';
import 'radio_player.dart';

/// FM Radio: Aruppukottai channels first, then all FM channels. Tap a channel to listen live.
class RadioScreen extends StatefulWidget {
  const RadioScreen({super.key});

  @override
  State<RadioScreen> createState() => _RadioScreenState();
}

class _RadioScreenState extends State<RadioScreen> {
  bool _local = true;

  @override
  void dispose() {
    radioPlayer.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([app, radioPlayer]),
      builder: (context, _) {
        final all = radioStations();
        final hasLocal = all.any((s) => s.local);
        final showLocal = _local && hasLocal;
        final list = all.where((s) => showLocal ? s.local : true).toList();
        return Scaffold(
          backgroundColor: kNxBg,
          body: SafeArea(
            child: Column(
              children: [
                const NxTopBar(),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                    children: [
                      Text(app.tr('LIVE', 'நேரலை'), style: ts(13, weight: FontWeight.w800, color: kNxGoldDark)),
                      const SizedBox(height: 4),
                      Text(app.tr('FM Radio', 'FM ரேடியோ'), style: ts(30, weight: FontWeight.w800, color: kNxInk, height: 1.15)),
                      const SizedBox(height: 6),
                      Text(
                        app.tr('Songs and news from Aruppukottai and all FM channels.', 'அருப்புக்கோட்டை மற்றும் அனைத்து FM சேனல்களின் பாடல்கள், செய்திகள்.'),
                        style: ts(15, color: kNxMuted, height: 1.35),
                      ),
                      const SizedBox(height: 16),
                      Row(children: [
                        NxChip(app.tr('Aruppukottai', 'அருப்புக்கோட்டை'), selected: showLocal, onTap: () => setState(() => _local = true)),
                        const SizedBox(width: 10),
                        NxChip(app.tr('All FM', 'அனைத்து FM'), selected: !showLocal, onTap: () => setState(() => _local = false)),
                      ]),
                      const SizedBox(height: 16),
                      if (list.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 40),
                          child: Center(child: Text(app.tr('No channels yet.', 'சேனல்கள் இன்னும் சேர்க்கப்படவில்லை.'), style: ts(16, color: kNxMuted))),
                        )
                      else
                        for (final s in list) _StationTile(s),
                    ],
                  ),
                ),
                if (radioPlayer.current != null) const _NowPlaying(),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Logo extends StatelessWidget {
  final RadioStation s;
  final double size;

  const _Logo(this.s, this.size);

  @override
  Widget build(BuildContext context) {
    final url = s.logo.isEmpty ? null : repo.mediaUrl(s.logo);
    final fallback = Icon(Icons.radio_rounded, color: kNxGold, size: size * 0.5);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: kNxSoft, shape: BoxShape.circle, border: Border.all(color: kNxBorder)),
      clipBehavior: Clip.antiAlias,
      child: url == null
          ? fallback
          : CachedNetworkImage(imageUrl: url, fit: BoxFit.cover, errorWidget: (_, __, ___) => fallback, placeholder: (_, __) => fallback),
    );
  }
}

class _StationTile extends StatelessWidget {
  final RadioStation s;

  const _StationTile(this.s);

  @override
  Widget build(BuildContext context) {
    final isCurrent = radioPlayer.current?.key == s.key;
    final on = isCurrent && (radioPlayer.playing || radioPlayer.loading);
    final usable = s.hasUrl;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: isCurrent ? kNxGold : kNxBorder, width: isCurrent ? 1.6 : 1.2),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: usable
              ? () => on ? radioPlayer.toggle() : radioPlayer.play(s)
              : () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(app.tr('This channel link is coming soon.', 'இந்த சேனல் விரைவில் வரும்.')))),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              _Logo(s, 54),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(17, weight: FontWeight.w800, color: usable ? kNxInk : kNxMuted)),
                  const SizedBox(height: 3),
                  Text(
                    !usable
                        ? app.tr('Link coming soon', 'விரைவில்')
                        : (s.freq.isEmpty ? app.tr('Live', 'நேரலை') : '${s.freq} FM'),
                    style: ts(14, color: kNxMuted),
                  ),
                ]),
              ),
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: usable ? kNxNavy : kNxSoft, shape: BoxShape.circle),
                child: isCurrent && radioPlayer.loading
                    ? const Padding(padding: EdgeInsets.all(13), child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                    : Icon(on ? Icons.pause_rounded : Icons.play_arrow_rounded, color: usable ? Colors.white : kNxMuted, size: 28),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _NowPlaying extends StatelessWidget {
  const _NowPlaying();

  @override
  Widget build(BuildContext context) {
    final s = radioPlayer.current!;
    final err = radioPlayer.error;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 14, 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: kNxBorder)),
        boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, -3))],
      ),
      child: Row(children: [
        _Logo(s, 46),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(16, weight: FontWeight.w800, color: kNxInk)),
            const SizedBox(height: 2),
            Text(
              err ?? (radioPlayer.loading ? app.tr('Connecting...', 'இணைக்கிறது...') : (radioPlayer.playing ? app.tr('Playing live', 'நேரலை ஒலிக்கிறது') : app.tr('Paused', 'நிறுத்தப்பட்டது'))),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: ts(13, color: err == null ? kNxMuted : kRed),
            ),
          ]),
        ),
        IconButton(
          onPressed: radioPlayer.toggle,
          iconSize: 38,
          color: kNxNavy,
          icon: Icon(radioPlayer.playing || radioPlayer.loading ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded),
        ),
        IconButton(onPressed: radioPlayer.stop, icon: const Icon(Icons.close_rounded, color: kNxMuted)),
      ]),
    );
  }
}
