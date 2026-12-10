/// Word helpers of the assistant: cleaning the question, finding words, and matching town / station names
/// even when someone types Tamil words in English letters ("madhurai", "maduraiku", "aruppukotai").

final RegExp _tamil = RegExp(r'[஀-௿]');

bool asIsTamil(String s) => _tamil.hasMatch(s);

String asStr(dynamic v) => (v ?? '').toString().trim();

List<Map<String, dynamic>> asRows(dynamic v) =>
    [for (final x in (v as List<dynamic>? ?? const <dynamic>[])) if (x is Map) Map<String, dynamic>.from(x)];

/// lower case, only Tamil letters / a-z / 0-9, single spaces.
String asNorm(String s) {
  final b = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    final ok = (r >= 0x0B80 && r <= 0x0BFF) || (r >= 97 && r <= 122) || (r >= 48 && r <= 57);
    b.write(ok ? String.fromCharCode(r) : ' ');
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

class AsTok {
  final String t;
  final int start;
  final int end;
  const AsTok(this.t, this.start, this.end);
}

List<AsTok> asTokens(String n) {
  final out = <AsTok>[];
  var i = 0;
  for (final t in n.split(' ')) {
    if (t.isEmpty) {
      i += 1;
      continue;
    }
    out.add(AsTok(t, i, i + t.length));
    i += t.length + 1;
  }
  return out;
}

/// Sound-alike key of an English-letter word: "madurai" / "madhurai" / "maduri" give the same key.
String asKey(String s) {
  var x = s.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
  x = x
      .replaceAll('th', 't')
      .replaceAll('dh', 'd')
      .replaceAll('sh', 's')
      .replaceAll('ph', 'p')
      .replaceAll('ee', 'i')
      .replaceAll('oo', 'u')
      .replaceAll('aa', 'a')
      .replaceAll('w', 'v')
      .replaceAll('z', 's')
      .replaceAll('x', 'ks');
  x = x.replaceAll(RegExp(r'[aeiou]'), '');
  x = x.replaceAllMapped(RegExp(r'(.)\1+'), (m) => m.group(1)!);
  return x;
}

/// Does the question contain any of [words]?  Tamil words match anywhere; English words match a whole word
/// (or the start of a longer word when the word has 4+ letters, so "buses" matches "bus" only through its own entry).
bool asHas(String n, List<AsTok> toks, Iterable<String> words) {
  for (final w in words) {
    if (w.isEmpty) continue;
    if (asIsTamil(w) || w.contains(' ')) {
      if (n.contains(w)) return true;
    } else {
      for (final t in toks) {
        if (t.t == w || (w.length >= 4 && t.t.startsWith(w))) return true;
        // spelling mistakes ("electrcian", "electriccccian", "plumbar"): same sound-alike key, only for longer English words
        if (w.length >= 5 && t.t.length >= 4 && !asIsTamil(t.t) && asKey(w).length >= 4 && asKey(t.t) == asKey(w)) return true;
      }
    }
  }
  return false;
}

/// A town / station that can be found in the question.
class AsCand {
  final int id;
  final List<String> names;
  final bool pri; // a town wins over its bus stand when both have the same words
  const AsCand(this.id, this.names, {this.pri = false});
}

class AsHit {
  final int id;
  final int start;
  final int end;
  final bool pri;
  const AsHit(this.id, this.start, this.end, this.pri);
}

const List<String> _suffixes = ['kku', 'ku', 'ukku', 'la', 'ila', 'il', 'irundhu', 'irunthu', 'lirundhu', 'ilirundhu'];

List<AsHit> asFindPlaces(String n, List<AsTok> toks, List<AsCand> cands) {
  final raw = <AsHit>[];
  for (final c in cands) {
    for (final name in c.names) {
      final nn = asNorm(name);
      if (nn.isEmpty) continue;
      if (asIsTamil(nn)) {
        final i = n.indexOf(nn);
        if (i >= 0) raw.add(AsHit(c.id, i, i + nn.length, c.pri));
        continue;
      }
      final key = asKey(nn);
      if (key.length < 3) continue;
      for (var w = 1; w <= 3; w++) {
        for (var i = 0; i + w <= toks.length; i++) {
          final first = toks[i];
          final last = toks[i + w - 1];
          final joined = [for (var k = i; k < i + w; k++) toks[k].t].join();
          if (asKey(joined) == key) {
            raw.add(AsHit(c.id, first.start, last.end, c.pri));
          } else if (w == 1) {
            // "maduraiku" = "madurai" + "ku"
            for (final suf in _suffixes) {
              if (joined.length > suf.length + 2 && joined.endsWith(suf) && asKey(joined.substring(0, joined.length - suf.length)) == key) {
                raw.add(AsHit(c.id, first.start, last.end - suf.length, c.pri));
                break;
              }
            }
          }
        }
      }
    }
  }
  // longest first, then towns first; drop hits that overlap one we already kept
  raw.sort((a, b) {
    final c = (b.end - b.start).compareTo(a.end - a.start);
    if (c != 0) return c;
    return (b.pri ? 1 : 0).compareTo(a.pri ? 1 : 0);
  });
  final kept = <AsHit>[];
  for (final h in raw) {
    var clash = false;
    for (final k in kept) {
      if (h.start < k.end && k.start < h.end) {
        clash = true;
        break;
      }
    }
    if (!clash) kept.add(h);
  }
  kept.sort((a, b) => a.start.compareTo(b.start));
  return kept;
}

const List<String> _fromWords = ['irundhu', 'irunthu', 'lirundhu', 'ilirundhu', 'illirundhu', 'இருந்து', 'லிருந்து', 'இலிருந்து', 'from'];
const List<String> _toWords = ['kku', 'ku', 'to', 'க்கு', 'கு', 'varai', 'வரை'];

/// 'f' = this place is where the journey starts, 't' = where it ends, '' = the question does not say.
String asRole(String n, AsHit h) {
  final before = n.substring(0, h.start).trimRight();
  if (before == 'from' || before.endsWith(' from')) return 'f';
  if (before == 'to' || before.endsWith(' to')) return 't';
  final r = n.substring(h.end).trimLeft();
  for (final m in _fromWords) {
    if (r.startsWith(m)) return 'f';
  }
  for (final m in _toWords) {
    if (r.startsWith(m)) return 't';
  }
  return '';
}

/// [from, to] ids from the places found in the question. [home] is used when only one place is given.
List<int?> asPair(String n, List<AsHit> hits, int? home) {
  int? from;
  int? to;
  final loose = <int>[];
  for (final h in hits) {
    final r = asRole(n, h);
    if (r == 'f' && from == null) {
      from = h.id;
    } else if (r == 't' && to == null) {
      to = h.id;
    } else {
      loose.add(h.id);
    }
  }
  if (from == null && to == null) {
    if (loose.length >= 2) {
      from = loose[0];
      to = loose[1];
    } else if (loose.length == 1) {
      to = loose[0];
      from = home;
    }
  } else if (from == null) {
    from = loose.isNotEmpty ? loose.first : home;
  } else if (to == null) {
    to = loose.isNotEmpty ? loose.first : null;
  }
  if (from != null && from == to) to = null;
  return [from, to];
}
