import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';

import '../app_state.dart';
import '../bus/bus_repo.dart';

/// One radio channel. The list comes from the server settings Radio.S01, Radio.S02 ...
/// Each value is: Group|Name|Frequency|StreamLink|LogoFile   (Group = local or all)
/// StreamLink can be: a direct http(s) link, EMPTY (the app finds a working stream by the channel name),
/// or  rb:search words  (the app searches the free Radio Browser directory with those words).
class RadioStation {
  final String key;
  final bool local;
  final String name;
  final String freq;
  final String url;
  final String logo;

  const RadioStation({required this.key, required this.local, required this.name, required this.freq, required this.url, required this.logo});

  bool get hasUrl => url.startsWith('http') || url.isEmpty || url.startsWith('rb:');
  bool get isAuto => !url.startsWith('http');
  String get searchWords => url.startsWith('rb:') ? url.substring(3).trim() : name;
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


// ---------------------------------------------------------------------------------------------
// Finds a working stream for a channel with no fixed link (free Radio Browser directory)
// ---------------------------------------------------------------------------------------------

const List<String> _rbHosts = ['de1.api.radio-browser.info', 'de2.api.radio-browser.info', 'nl1.api.radio-browser.info', 'at1.api.radio-browser.info'];

Future<String?> _rbSearch(String words, {required bool india}) async {
  final q = words.toLowerCase().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
  for (final h in _rbHosts) {
    try {
      final uri = Uri.https(h, '/json/stations/search', {
        'name': words,
        if (india) 'countrycode': 'IN',
        'hidebroken': 'true',
        'order': 'votes',
        'reverse': 'true',
        'limit': '25',
      });
      final r = await http.get(uri, headers: {'User-Agent': 'ILoveAruppukottai/1.0'}).timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) continue;
      final list = jsonDecode(r.body);
      if (list is! List) continue;
      String? best;
      var bestScore = -1;
      for (final e in list) {
        if (e is! Map) continue;
        final url = (e['url_resolved'] ?? '').toString();
        if (!url.startsWith('http')) continue;
        if ((e['lastcheckok'] ?? 1).toString() == '0') continue;
        final name = (e['name'] ?? '').toString().toLowerCase();
        var score = q.where((w) => name.contains(w)).length * 10;
        if (url.startsWith('https')) score += 3;
        final codec = (e['codec'] ?? '').toString().toUpperCase();
        if (codec == 'MP3' || codec == 'AAC' || codec == 'AAC+') score += 2;
        if (score > bestScore) {
          bestScore = score;
          best = url;
        }
      }
      if (best != null && bestScore >= q.length * 10) return best;
      if (best != null) return best;
    } catch (_) {}
  }
  return null;
}

/// The link to play: the fixed one, or (for empty / rb: channels) one found by name and remembered for a day.
Future<String?> radioResolve(RadioStation s, {bool fresh = false}) async {
  if (!s.isAuto) return s.url;
  final ck = 'radio.rb.${s.key}.${s.searchWords}';
  if (!fresh) {
    try {
      final c = app.getString(ck);
      if (c != null && c.contains('|')) {
        final i = c.indexOf('|');
        final t = int.tryParse(c.substring(0, i)) ?? 0;
        if (DateTime.now().millisecondsSinceEpoch - t < 24 * 3600 * 1000) return c.substring(i + 1);
      }
    } catch (_) {}
  }
  var u = await _rbSearch(s.searchWords, india: true);
  u ??= await _rbSearch(s.searchWords, india: false);
  if (u != null) {
    try {
      await app.setString(ck, '${DateTime.now().millisecondsSinceEpoch}|$u');
    } catch (_) {}
  }
  return u;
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
      var u = await radioResolve(s);
      if (u == null) throw Exception('no stream');
      try {
        await _p.setUrl(u);
      } catch (_) {
        // the remembered link may be old: search again once
        if (!s.isAuto) rethrow;
        u = await radioResolve(s, fresh: true);
        if (u == null) rethrow;
        await _p.setUrl(u);
      }
      if (current != s) return; // another channel was chosen meanwhile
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
