import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../app_state.dart';
import '../bus/bus_repo.dart';

/// One radio channel. The list comes from the server settings Radio.S01, Radio.S02 ...
/// Each value is: Group|Name|Frequency|StreamLink|LogoFile   (Group = local or all)
class RadioStation {
  final String key;
  final bool local;
  final String name;
  final String freq;
  final String url;
  final String logo;

  const RadioStation({required this.key, required this.local, required this.name, required this.freq, required this.url, required this.logo});

  bool get hasUrl => url.startsWith('http');
}

List<RadioStation> radioStations() {
  final keys = repo.settings.keys.where((k) => RegExp(r'^Radio\.S\d+$').hasMatch(k)).toList()..sort();
  final out = <RadioStation>[];
  for (final k in keys) {
    final p = (repo.settings[k] ?? '').split('|').map((e) => e.trim()).toList();
    if (p.length < 2 || p[1].isEmpty) continue;
    String at(int i) => i < p.length ? p[i] : '';
    out.add(RadioStation(
      key: k,
      local: at(0).toLowerCase() != 'all',
      name: p[1],
      freq: at(2),
      url: at(3),
      logo: at(4),
    ));
  }
  return out;
}

bool radioEnabled() => (repo.settings['Radio.Enabled'] ?? '0') == '1';

/// One player for the whole app. Music stops when the Radio screen is closed.
class RadioPlayer extends ChangeNotifier {
  final AudioPlayer _p = AudioPlayer();
  RadioStation? current;
  bool loading = false;
  bool playing = false;
  String? error;

  RadioPlayer() {
    _p.playerStateStream.listen((s) {
      playing = s.playing && s.processingState != ProcessingState.completed && s.processingState != ProcessingState.idle;
      loading = current != null &&
          error == null &&
          (s.processingState == ProcessingState.loading || s.processingState == ProcessingState.buffering);
      notifyListeners();
    });
  }

  Future<void> play(RadioStation s) async {
    current = s;
    error = null;
    loading = true;
    notifyListeners();
    try {
      await _p.stop();
      await _p.setUrl(s.url);
      unawaited(_p.play());
    } catch (_) {
      error = app.tr('Could not play this channel. Try another one.', 'இந்த சேனலை இயக்க முடியவில்லை. வேறு சேனலை முயற்சிக்கவும்.');
      loading = false;
      playing = false;
      notifyListeners();
    }
  }

  Future<void> toggle() async {
    final s = current;
    if (s == null) return;
    if (playing || loading) {
      await _p.stop();
      loading = false;
      playing = false;
      notifyListeners();
    } else {
      await play(s);
    }
  }

  Future<void> stop() async {
    await _p.stop();
    current = null;
    loading = false;
    playing = false;
    error = null;
    notifyListeners();
  }
}

final RadioPlayer radioPlayer = RadioPlayer();
