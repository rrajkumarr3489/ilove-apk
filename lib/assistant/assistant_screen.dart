import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../bus/bus_results_screen.dart';
import '../bus/route_detail_screen.dart';
import '../classifieds.dart' show JobDetailScreen;
import '../home_shell.dart' show openTile, orderedTiles;
import '../new_header.dart';
import '../theme.dart';
import '../trains/train_screen.dart';
import 'assistant_engine.dart';
import 'assistant_store.dart';

const List<Color> _kGrad = [Color(0xFF2B7BAE), Color(0xFF1B4F80)];

BoxDecoration _box({double r = 18}) => BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(r), border: Border.all(color: kNxBorder, width: 1.3));

Widget _chip(String label, VoidCallback onTap, {IconData? icon}) => GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: kNxSoft, borderRadius: BorderRadius.circular(20), border: Border.all(color: kNxBorder, width: 1.3)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 16, color: kNxNavy), const SizedBox(width: 6)],
          Flexible(child: Text(label, style: ts(14, weight: FontWeight.w700, color: kNxNavy))),
        ]),
      ),
    );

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
        title: Text(app.tr('Clear chat history?', 'உரையாடல் வரலாற்றை அழிக்கவா?'), style: ts(16, weight: FontWeight.w800)),
        content: Text(app.tr('This removes the chat saved on this phone.', 'இந்த போனில் சேமிக்கப்பட்ட உரையாடல் அழிக்கப்படும்.'), style: ts(14)),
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

  Color _kindColor(String k) => kNxNavy;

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

  Widget _hero() => Column(children: [
        NxHero(
          eyebrow: app.tr('Ask anything', 'எதையும் கேளுங்கள்'),
          title: app.tr('AI Assistant', 'AI உதவியாளர்'),
          subtitle: app.tr('Bus, train, autos, services, jobs, news', 'பஸ், ரயில், ஆட்டோ, சேவை, வேலை, செய்தி'),
          place: app.tr('Aruppukottai', 'அருப்புக்கோட்டை'),
          asset: 'ai',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: _chip(_searching ? app.tr('Close search', 'தேடலை மூடு') : app.tr('Search chat', 'உரையாடலில் தேடு'), () => setState(() {
                  _searching = !_searching;
                  _q = '';
                }), icon: _searching ? Icons.close_rounded : Icons.search_rounded),
          ),
        ),
      ]);

  Widget _avatar() => Container(
        width: 30,
        height: 30,
        margin: const EdgeInsets.only(right: 8, top: 2),
        decoration: const BoxDecoration(gradient: LinearGradient(colors: _kGrad), shape: BoxShape.circle),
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
            gradient: const LinearGradient(colors: _kGrad),
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(22), topRight: Radius.circular(22), bottomLeft: Radius.circular(22), bottomRight: Radius.circular(6)),
          ),
          child: Text(m.text, style: ts(15, weight: FontWeight.w600, color: Colors.white, height: 1.35)),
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
        decoration: _box(r: 18),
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
                    Flexible(child: Text(c.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(15, weight: FontWeight.w800, height: 1.25))),
                    if (c.badge.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: col.withAlpha(28), borderRadius: BorderRadius.circular(8)),
                        child: Text(c.badge, style: ts(12.5, weight: FontWeight.w800, color: col)),
                      ),
                    ],
                  ]),
                  if (c.sub.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(c.sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(12.5, color: kNxMuted, height: 1.25))),
                  if (c.meta.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(c.meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, weight: FontWeight.w700, color: col))),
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
                  decoration: _box(r: 22),
                  child: Text(m.text, style: ts(15, weight: FontWeight.w600, height: 1.4)),
                ),
                for (final c in m.cards) _card(c),
                if (m.actions.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final a in m.actions) _chip(a.label, () => _run(a.action), icon: Icons.open_in_new_rounded),
                    ]),
                  ),
                if (m.chips.isNotEmpty && last)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final s in m.chips) _chip(s, () => _send(s)),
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
            decoration: _box(r: 22),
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
          decoration: BoxDecoration(color: kNxSoft, borderRadius: BorderRadius.circular(12)),
          child: Text(label, style: ts(12.5, weight: FontWeight.w700, color: kNxNavy)),
        ),
      ),
    );
  }

  Widget _searchBox() => Container(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: _box(r: 18),
        child: Row(children: [
          const Icon(Icons.search_rounded, color: kNxNavy, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              autofocus: true,
              onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
              style: ts(14.5),
              decoration: InputDecoration(border: InputBorder.none, hintText: app.tr('Search your last 30 days chat', 'கடந்த 30 நாள் உரையாடலில் தேடு'), hintStyle: ts(14, color: kNxMuted)),
            ),
          ),
        ]),
      );

  Widget _inputBar() {
    return Container(
      padding: EdgeInsets.fromLTRB(12, 8, 12, 8 + MediaQuery.of(context).padding.bottom * 0),
      decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: kNxBorder))),
      child: SafeArea(
        top: false,
        child: Row(children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: kNxBg, borderRadius: BorderRadius.circular(26), border: Border.all(color: kNxBorder, width: 1.4)),
              child: TextField(
                controller: _in,
                focusNode: _focus,
                textInputAction: TextInputAction.send,
                onSubmitted: _send,
                minLines: 1,
                maxLines: 3,
                style: ts(15),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: app.tr('Ask about bus, train, auto, jobs...', 'பஸ், ரயில், ஆட்டோ, வேலை பற்றி கேளுங்கள்...'),
                  hintStyle: ts(14, color: kNxMuted),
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
              decoration: const BoxDecoration(gradient: LinearGradient(colors: _kGrad), shape: BoxShape.circle),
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
        final items = <Widget>[];
        if (_searching) items.add(_searchBox());
        if (_q.isEmpty) {
          if (all.isEmpty) items.add(Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: _botBubble(AssistantEngine.instance.welcome(), last: true)));
        } else if (list.isEmpty) {
          items.add(Padding(
            padding: const EdgeInsets.all(32),
            child: Center(child: Text(app.tr('Nothing found in the last 30 days.', 'கடந்த 30 நாட்களில் எதுவும் இல்லை.'), style: ts(14, color: kNxMuted))),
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
            style: ts(12.5, color: kNxMuted),
          ),
        ));
        if (all.isNotEmpty) {
          items.add(Center(
            child: TextButton.icon(
              onPressed: _clear,
              icon: const Icon(Icons.delete_outline_rounded, size: 18, color: kNxNavy),
              label: Text(app.tr('Clear history', 'வரலாற்றை அழி'), style: ts(13, weight: FontWeight.w800, color: kNxNavy)),
            ),
          ));
        }
        return Scaffold(
          backgroundColor: kNxBg,
          body: Column(children: [
            const NxTopBar(),
            Expanded(child: ListView(controller: _sc, padding: const EdgeInsets.only(bottom: 8), children: [_hero(), ...items])),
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
            decoration: BoxDecoration(color: kNxNavy.withAlpha((90 + 165 * (((_c.value * 3 - i) % 3 + 3) % 3 < 1 ? 1 - ((_c.value * 3 - i) % 3 + 3) % 3 : 0)).round()), shape: BoxShape.circle),
          ),
      ]),
    );
  }
}
