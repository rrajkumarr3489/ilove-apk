import 'dart:convert';

import '../app_state.dart';

/// One card inside an answer (a bus, a train, a driver, a technician, a job, a news item ...).
class AsCard {
  final String kind; // bus, train, rides, service, job, news
  final String title;
  final String sub;
  final String meta;
  final String badge;
  final String phone;
  final Map<String, dynamic> action; // what happens when the card is tapped ({} = nothing)

  const AsCard({
    required this.kind,
    required this.title,
    this.sub = '',
    this.meta = '',
    this.badge = '',
    this.phone = '',
    this.action = const <String, dynamic>{},
  });

  Map<String, dynamic> toJson() => {'k': kind, 't': title, 's': sub, 'm': meta, 'b': badge, 'p': phone, 'a': action};

  factory AsCard.fromJson(Map<String, dynamic> j) => AsCard(
        kind: (j['k'] ?? '').toString(),
        title: (j['t'] ?? '').toString(),
        sub: (j['s'] ?? '').toString(),
        meta: (j['m'] ?? '').toString(),
        badge: (j['b'] ?? '').toString(),
        phone: (j['p'] ?? '').toString(),
        action: j['a'] is Map ? Map<String, dynamic>.from(j['a'] as Map) : <String, dynamic>{},
      );
}

/// A button under an answer ("All buses", "Open Local Rides" ...).
class AsAction {
  final String label;
  final Map<String, dynamic> action;
  const AsAction(this.label, this.action);

  Map<String, dynamic> toJson() => {'l': label, 'a': action};
  factory AsAction.fromJson(Map<String, dynamic> j) =>
      AsAction((j['l'] ?? '').toString(), j['a'] is Map ? Map<String, dynamic>.from(j['a'] as Map) : <String, dynamic>{});
}

/// One chat message (the person's question, or the assistant's answer).
class AsMsg {
  final int id; // milliseconds since 1970 = also the time it was sent
  final bool user;
  final String text;
  final List<AsCard> cards;
  final List<AsAction> actions;
  final List<String> chips;

  const AsMsg({
    required this.id,
    required this.user,
    required this.text,
    this.cards = const <AsCard>[],
    this.actions = const <AsAction>[],
    this.chips = const <String>[],
  });

  DateTime get at => DateTime.fromMillisecondsSinceEpoch(id);

  /// All the words of this message (used by the history search).
  String get searchText => '$text ${cards.map((c) => '${c.title} ${c.sub}').join(' ')}'.toLowerCase();

  Map<String, dynamic> toJson() => {
        'i': id,
        'u': user,
        't': text,
        'c': [for (final c in cards) c.toJson()],
        'x': [for (final a in actions) a.toJson()],
        'h': chips,
      };

  factory AsMsg.fromJson(Map<String, dynamic> j) => AsMsg(
        id: (j['i'] as num?)?.toInt() ?? 0,
        user: j['u'] == true,
        text: (j['t'] ?? '').toString(),
        cards: [for (final c in (j['c'] as List<dynamic>? ?? const <dynamic>[])) if (c is Map) AsCard.fromJson(Map<String, dynamic>.from(c))],
        actions: [for (final a in (j['x'] as List<dynamic>? ?? const <dynamic>[])) if (a is Map) AsAction.fromJson(Map<String, dynamic>.from(a))],
        chips: [for (final h in (j['h'] as List<dynamic>? ?? const <dynamic>[])) h.toString()],
      );
}

/// The chat history. It lives ONLY on the person's own phone (nothing goes to the server)
/// and anything older than [keepDays] days is removed automatically.
class AssistantStore {
  static const String _key = 'assistant.chat.v1';
  static const int keepDays = 30;
  static const int maxMessages = 200;

  List<AsMsg> msgs = <AsMsg>[];
  bool loaded = false;

  void load() {
    if (loaded) return;
    loaded = true;
    try {
      final raw = app.getString(_key);
      if (raw != null && raw.isNotEmpty) {
        final d = jsonDecode(raw);
        if (d is List) {
          msgs = [for (final e in d) if (e is Map) AsMsg.fromJson(Map<String, dynamic>.from(e))];
        }
      }
    } catch (_) {
      msgs = <AsMsg>[];
    }
    _prune();
    save();
  }

  void _prune() {
    final cut = DateTime.now().subtract(const Duration(days: keepDays)).millisecondsSinceEpoch;
    msgs = msgs.where((m) => m.id >= cut).toList();
    if (msgs.length > maxMessages) msgs = msgs.sublist(msgs.length - maxMessages);
  }

  void add(AsMsg m) {
    msgs.add(m);
    _prune();
    save();
  }

  void clear() {
    msgs = <AsMsg>[];
    save();
  }

  void save() {
    try {
      app.setString(_key, jsonEncode([for (final m in msgs) m.toJson()]));
    } catch (_) {
      // history is a convenience; never break the chat because of it
    }
  }
}

final AssistantStore assistantStore = AssistantStore();
