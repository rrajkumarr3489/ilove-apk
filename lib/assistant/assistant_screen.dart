import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../bus/bus_results_screen.dart';
import '../bus/route_detail_screen.dart';
import '../classifieds.dart' show JobDetailScreen;
import '../home_shell.dart' show openTile, orderedTiles;
import '../screen_header.dart';
import '../theme.dart' hide ts;
import '../trains/train_screen.dart';
import '../ui_unify.dart';
import '../widgets.dart' show LangToggle;
import 'assistant_engine.dart';
import 'assistant_store.dart';

/// AI Assistant: the person asks in Tamil / English / Tanglish, the app answers from its own data (no AI service, no cost).
/// The chat is saved only on this phone and removed after 30 days.
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  final TextEditingController _in = TextEditingController();
  final ScrollController _sc = ScrollController();
  final FocusNode _focus = FocusNode();
  bool _busy = false;
  bool _searching = false;
  String _q = '';

  @override
  void initState() {
    super.initState();
    assistantStore.load();
  }

  @override
  void dispose() {
    _in.dispose();
    _sc.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _toEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_sc.hasClients) return;
      _sc.animateTo(_sc.position.maxScrollExtent, duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
    });
  }

  Future<void> _send(String text) async {
    final q = text.trim();
    if (q.isEmpty || _busy) return;
    _in.clear();
    final um = AsMsg(id: DateTime.now().millisecondsSinceEpoch, user: true, text: q);
    assistantStore.add(um);
    setState(() {
      _busy = true;
      _searching = false;
      _q = '';
    });
    _toEnd();
    AsMsg reply;
    try {
      reply = await AssistantEngine.instance.answer(q);
    } catch (_) {
      reply = AsMsg(id: DateTime.now().millisecondsSinceEpoch + 1, user: false, text: app.tr('Something went wrong. Please try again.', 'ஏதோ தவறு நடந்தது. மீண்டும் முயற்சிக்கவும்.'));
    }
    if (!mounted) return;
    assistantStore.add(reply);
    setState(() => _busy = false);
    _toEnd();
  }

  Future<void> _clear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(app.tr('Clear chat history?', 'உரையாடல் வரலாற்றை அழிக்கவா?'), style: uts(16, weight: FontWeight.w800)),
        content: Text(app.tr('This removes the chat saved on this phone.', 'இந்த போனில் சேமிக்கப்பட்ட உரையாடல் அழிக்கப்படும்.'), style: uts(14)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(app.tr('Cancel', 'வேண்டாம்'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(app.tr('Clear', 'அழி'), style: const TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (ok == true) {
      assistantStore.clear();
      if (mounted) setState(() {});
    }
  }

  Future<void> _call(String phone) async {
    final d = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (d.isEmpty) return;
    await launchUrl(Uri.parse('tel:$d'));
  }

  Future<void> _run(Map<String, dynamic> a) async {
    final t = a['t']?.toString() ?? '';
    DateTime date() => DateTime.tryParse(a['date']?.toString() ?? '') ?? DateTime.now();
    int? n(String k) => a[k] is num ? (a[k] as num).toInt() : int.tryParse('${a[k]}');
    final nav = Navigator.of(context);
    if (t == 'route') {
      final rid = n('routeId');
      if (rid == null) return;
      nav.push(MaterialPageRoute(builder: (_) => RouteDetailScreen(routeId: rid, tripId: n('tripId'), date: date(), boardId: n('from'), alightId: n('to'))));
    } else if (t == 'bus') {
      final f = n('from');
      final to = n('to');
      if (f == null || to == null) return;
      nav.push(MaterialPageRoute(builder: (_) => BusResultsScreen(fromId: f, toId: to, viaId: null, date: date())));
    } else if (t == 'trainResults') {
      final f = n('from');
      final to = n('to');
      if (f == null || to == null) return;
      nav.push(MaterialPageRoute(builder: (_) => TrainResultsScreen(fromId: f, toId: to, date: date())));
    } else if (t == 'trainBoard') {
      final s = n('station');
      if (s == null) return;
      nav.push(MaterialPageRoute(builder: (_) => TrainBoardScreen(stationId: s, date: date())));
    } else if (t == 'job') {
      final j = a['job'];
      if (j is Map) nav.push(MaterialPageRoute(builder: (_) => JobDetailScreen(job: Map<String, dynamic>.from(j))));
    } else if (t == 'url') {
      final u = Uri.tryParse(a['url']?.toString() ?? '');
      if (u != null) await launchUrl(u, mode: LaunchMode.externalApplication);
    } else if (t == 'module') {
      final key = a['key']?.toString() ?? '';
      for (final tile in orderedTiles()) {
        if (tile.key == key) {
          openTile(context, tile);
          return;
        }
      }
    }
  }

  // ------------------------------------------------------------------ UI

  Color _kindColor(String k) {
    switch (k) {
      case 'bus':
        return kTileBus;
      case 'train':
        return kTileTrain;
      case 'rides':
        return kTileParcel;
      case 'service':
        return kTileServices;
      case 'job':
        return kTileJobs;
      case 'news':
        return kTileNews;
    }
    return kTileAi;
  }

  IconData _kindIcon(String k) {
    switch (k) {
      case 'bus':
        return Icons.directions_bus_rounded;
      case 'train':
        return Icons.train_rounded;
      case 'rides':
        return Icons.local_taxi_rounded;
      case 'service':
        return Icons.handyman_rounded;
      case 'job':
        return Icons.work_outline_rounded;
      case 'news':
        return Icons.newspaper_rounded;
    }
    return Icons.info_outline_rounded;
  }

  Widget _header() => ScreenHeader(
        kind: HeaderKind.assistant,
        title: app.tr('AI Assistant', 'AI உதவியாளர்'),
        subtitle: app.tr('Bus • Train • Autos • Services • Jobs • News', 'பஸ் • ரயில் • ஆட்டோ • சேவை • வேலை • செய்தி'),
        trailing: [
          HeaderButton(
            icon: _searching ? Icons.close_rounded : Icons.search_rounded,
            tooltip: app.tr('Search chat', 'தேடு'),
            onTap: () => setState(() {
              _searching = !_searching;
              _q = '';
            }),
          ),
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(color: Colors.white.withAlpha(235), borderRadius: BorderRadius.circular(24)),
            child: const LangToggle(),
          ),
        ],
      );

  Widget _avatar() => Container(
        width: 30,
        height: 30,
        margin: const EdgeInsets.only(right: 8, top: 2),
        decoration: BoxDecoration(color: kTileAi, shape: BoxShape.circle, boxShadow: [BoxShadow(color: kTileAi.withAlpha(70), blurRadius: 6, offset: const Offset(0, 2))]),
        child: const Icon(Icons.smart_toy_rounded, color: Colors.white, size: 17),
      );

  Widget _userBubble(AsMsg m) {
    return Align(
      alignment: Alignment.centerRight,
      child: GestureDetector(
        onLongPress: () {
          Clipboard.setData(ClipboardData(text: m.text));
        },
        onTap: () {
          _in.text = m.text;
          _focus.requestFocus();
        },
        child: Container(
          margin: const EdgeInsets.fromLTRB(56, 6, 0, 6),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: kTileAi,
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(18), topRight: Radius.circular(18), bottomLeft: Radius.circular(18), bottomRight: Radius.circular(4)),
            boxShadow: [BoxShadow(color: kTileAi.withAlpha(60), blurRadius: 8, offset: const Offset(0, 3))],
          ),
          child: Text(m.text, style: uts(15, weight: FontWeight.w600, color: Colors.white, height: 1.35)),
        ),
      ),
    );
  }

  Widget _card(AsCard c) {
    final col = _kindColor(c.kind);
    final hasAction = c.action.isNotEmpty;
    return GestureDetector(
      onTap: hasAction ? () => _run(c.action) : null,
      child: Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
        decoration: uBox(r: 14, shadow: false),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: col.withAlpha(30), borderRadius: BorderRadius.circular(11)),
              child: Icon(_kindIcon(c.kind), color: col, size: 21),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Flexible(child: Text(c.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: uts(15, weight: FontWeight.w800, height: 1.25))),
                    if (c.badge.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: col.withAlpha(28), borderRadius: BorderRadius.circular(8)),
                        child: Text(c.badge, style: uts(11, weight: FontWeight.w800, color: col)),
                      ),
                    ],
                  ]),
                  if (c.sub.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(c.sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: uts(12.5, color: kMuted, height: 1.25))),
                  if (c.meta.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(c.meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: uts(12.5, weight: FontWeight.w700, color: col))),
                ],
              ),
            ),
            if (c.phone.isNotEmpty)
              InkWell(
                customBorder: const CircleBorder(),
                onTap: () => _call(c.phone),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(color: Color(0xFF1E9E55), shape: BoxShape.circle),
                  child: const Icon(Icons.call_rounded, color: Colors.white, size: 20),
                ),
              )
            else if (hasAction)
              Icon(Icons.chevron_right_rounded, color: col),
          ],
        ),
      ),
    );
  }

  Widget _botBubble(AsMsg m, {required bool last}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _avatar(),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  margin: const EdgeInsets.only(right: 30),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: uBox(r: 18),
                  child: Text(m.text, style: uts(15, weight: FontWeight.w600, height: 1.4)),
                ),
                for (final c in m.cards) _card(c),
                if (m.actions.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final a in m.actions) uChip(a.label, false, () => _run(a.action), icon: Icons.open_in_new_rounded, accent: kTileAi),
                    ]),
                  ),
                if (m.chips.isNotEmpty && last)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final s in m.chips) uChip(s, false, () => _send(s), accent: kTileAi),
                    ]),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _typing() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          _avatar(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: uBox(r: 18),
            child: const _Dots(),
          ),
        ]),
      );

  Widget _dateSep(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays;
    final label = diff == 0 ? app.tr('Today', 'இன்று') : (diff == 1 ? app.tr('Yesterday', 'நேற்று') : '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(color: kTileAi.withAlpha(24), borderRadius: BorderRadius.circular(12)),
          child: Text(label, style: uts(11.5, weight: FontWeight.w700, color: kTileAi)),
        ),
      ),
    );
  }

  Widget _searchBox() => Container(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: uBox(r: 14),
        child: Row(children: [
          const Icon(Icons.search_rounded, color: kTileAi, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              autofocus: true,
              onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
              style: uts(14.5),
              decoration: InputDecoration(border: InputBorder.none, hintText: app.tr('Search your last 30 days chat', 'கடந்த 30 நாள் உரையாடலில் தேடு'), hintStyle: uts(14, color: kMuted)),
            ),
          ),
        ]),
      );

  Widget _inputBar() {
    return Container(
      padding: EdgeInsets.fromLTRB(12, 8, 12, 8 + MediaQuery.of(context).padding.bottom * 0),
      decoration: BoxDecoration(color: Colors.white, border: const Border(top: BorderSide(color: kBox)), boxShadow: [BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 10, offset: const Offset(0, -2))]),
      child: SafeArea(
        top: false,
        child: Row(children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: const Color(0xFFF5F8FE), borderRadius: BorderRadius.circular(24), border: Border.all(color: kBox)),
              child: TextField(
                controller: _in,
                focusNode: _focus,
                textInputAction: TextInputAction.send,
                onSubmitted: _send,
                minLines: 1,
                maxLines: 3,
                style: uts(15),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: app.tr('Ask about bus, train, auto, jobs...', 'பஸ், ரயில், ஆட்டோ, வேலை பற்றி கேளுங்கள்...'),
                  hintStyle: uts(14, color: kMuted),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            customBorder: const CircleBorder(),
            onTap: () => _send(_in.text),
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: kTileAi, shape: BoxShape.circle, boxShadow: [BoxShadow(color: kTileAi.withAlpha(80), blurRadius: 10, offset: const Offset(0, 4))]),
              child: const Icon(Icons.send_rounded, color: Colors.white, size: 22),
            ),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final all = assistantStore.msgs;
        final List<AsMsg> list = _q.isEmpty ? all : [for (final m in all) if (m.searchText.contains(_q)) m];
        final items = <Widget>[_header()];
        if (_searching) items.add(_searchBox());
        if (_q.isEmpty) {
          if (all.isEmpty) items.add(Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: _botBubble(AssistantEngine.instance.welcome(), last: true)));
        } else if (list.isEmpty) {
          items.add(Padding(
            padding: const EdgeInsets.all(32),
            child: Center(child: Text(app.tr('Nothing found in the last 30 days.', 'கடந்த 30 நாட்களில் எதுவும் இல்லை.'), style: uts(14, color: kMuted))),
          ));
        }
        DateTime? lastDay;
        for (var i = 0; i < list.length; i++) {
          final m = list[i];
          final d = DateTime(m.at.year, m.at.month, m.at.day);
          final sep = lastDay == null || d != lastDay;
          lastDay = d;
          items.add(Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (sep) _dateSep(m.at),
              m.user ? _userBubble(m) : _botBubble(m, last: i == list.length - 1 && _q.isEmpty),
            ]),
          ));
        }
        if (_busy) items.add(Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _typing()));
        items.add(Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 14),
          child: Text(
            app.tr('Chat is saved only on this phone and removed after 30 days.', 'உரையாடல் இந்த போனில் மட்டுமே சேமிக்கப்படும்; 30 நாட்களில் அழியும்.'),
            textAlign: TextAlign.center,
            style: uts(11.5, color: kMuted),
          ),
        ));
        if (all.isNotEmpty) {
          items.add(Center(
            child: TextButton.icon(
              onPressed: _clear,
              icon: const Icon(Icons.delete_outline_rounded, size: 18, color: kTileAi),
              label: Text(app.tr('Clear history', 'வரலாற்றை அழி'), style: uts(13, weight: FontWeight.w800, color: kTileAi)),
            ),
          ));
        }
        return Scaffold(
          backgroundColor: const Color(0xFFF5F8FE),
          body: Column(children: [
            Expanded(child: ListView(controller: _sc, padding: EdgeInsets.zero, children: items)),
            _inputBar(),
          ]),
        );
      },
    );
  }
}

class _Dots extends StatefulWidget {
  const _Dots();

  @override
  State<_Dots> createState() => _DotsState();
}

class _DotsState extends State<_Dots> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < 3; i++)
          Container(
            width: 8,
            height: 8,
            margin: EdgeInsets.only(right: i == 2 ? 0 : 5),
            decoration: BoxDecoration(color: kTileAi.withAlpha((90 + 165 * (((_c.value * 3 - i) % 3 + 3) % 3 < 1 ? 1 - ((_c.value * 3 - i) % 3 + 3) % 3 : 0)).round()), shape: BoxShape.circle),
          ),
      ]),
    );
  }
}
