import '../app_state.dart';
import '../bus/bus_api.dart';
import '../bus/bus_models.dart';
import '../bus/bus_repo.dart';
import '../bus/bus_widgets.dart';
import '../trains/train_repo.dart';
import 'assistant_store.dart';
import 'assistant_text.dart';

/// The words that tell the assistant what the person is asking about.
/// (The admin can add more words without a new app: Settings key "Assistant.Words",
///  for example   bus=perundhu,pasu;train=rayil;rides=taxi   -  public setting.)
const Map<String, List<String>> _kw = {
  'bus': ['bus', 'buses', 'perundhu', 'perunthu', 'pasu', 'பேருந்து', 'பேருந்துகள்', 'பஸ்', 'பஸ', 'பெருந்து'],
  'train': ['train', 'trains', 'rail', 'railway', 'rayil', 'ரயில்', 'ரெயில்', 'இரயில்', 'ரயில'],
  'rides': [
    'auto', 'autos', 'load auto', 'tricycle', 'tri cycle', 'carrier', 'rickshaw', 'driver', 'drivers', 'taxi', 'cab',
    'ஆட்டோ', 'லோடு', 'முச்சக்கர', 'டிரைவர்', 'ஓட்டுநர்', 'டாக்ஸி'
  ],
  'services': [
    'electrician', 'electric', 'plumber', 'plumbing', 'carpenter', 'mechanic', 'ac', 'fridge', 'painter', 'cleaning', 'repair',
    'technician', 'wiring', 'fan', 'pipe', 'leak', 'tank', 'current', 'எலக்ட்ரீஷியன்', 'பிளம்பர்', 'கார்பெண்டர்', 'பழுது', 'ஏசி',
    'மெக்கானிக்', 'டெக்னீசியன்', 'ஃபேன்', 'பேன்', 'குழாய்', 'கசிவு', 'பெயிண்ட்', 'கிளீனிங்', 'சுத்தம்'
  ],
  'serviceWeak': ['service', 'services', 'சேவை', 'சேவைகள்', 'வீட்டு சேவை', 'home service'],
  'jobs': ['job', 'jobs', 'vacancy', 'vacancies', 'hiring', 'recruitment', 'velai', 'vela', 'வேலை', 'வேலைகள்', 'வேலைவாய்ப்பு'],
  'news': ['news', 'seithi', 'seidhi', 'headline', 'headlines', 'செய்தி', 'செய்திகள்'],
  'greet': ['hi', 'hello', 'hey', 'hai', 'vanakkam', 'வணக்கம்', 'good morning', 'good evening', 'good afternoon'],
  'thanks': ['thanks', 'thank', 'nandri', 'tq', 'நன்றி'],
  'help': ['help', 'what can you do', 'options', 'menu', 'உதவி', 'என்ன செய்ய'],
};

/// Words that carry no search meaning (so "auto number venum Gandhi Nagar" searches only "gandhi nagar").
const Set<String> _stop = {
  'the', 'for', 'and', 'any', 'one', 'near', 'nearby', 'need', 'want', 'give', 'show', 'tell', 'get', 'please', 'pls', 'plz', 'number',
  'numbers', 'phone', 'contact', 'call', 'venum', 'vendum', 'vennum', 'kudu', 'kodu', 'irukka', 'irukku', 'iruka', 'iruku', 'ennaku',
  'enaku', 'sollu', 'sollunga', 'kaattu', 'stand', 'area', 'place', 'today', 'latest', 'new', 'current', 'details', 'list', 'with',
  'from', 'where', 'what', 'how', 'who', 'ila', 'la', 'ku', 'kku', 'oru', 'ellam', 'full', 'all', 'now', 'next', 'time', 'timing',
  'timings', 'there', 'here', 'about', 'ithu', 'idhu', 'antha', 'andha', 'ange', 'inge'
};

const Map<String, List<String>> _svcWords = {
  'electric': ['electric', 'electrician', 'current', 'curent', 'light', 'fan', 'switch', 'wiring', 'mcb', 'inverter', 'எலக்ட்ரீஷியன்', 'மின்', 'கரண்ட்', 'ஃபேன்', 'பேன்', 'லைட்'],
  'plumb': ['plumb', 'plumber', 'plumbing', 'pipe', 'tap', 'leak', 'tank', 'motor', 'bathroom', 'குழாய்', 'பிளம்பர்', 'கசிவு', 'டேப்', 'மோட்டார்'],
  'ac': ['ac', 'fridge', 'refrigerator', 'cooler', 'ஏசி', 'ஃப்ரிட்ஜ்', 'பிரிட்ஜ்'],
  'carpent': ['carpent', 'carpenter', 'door', 'wood', 'furniture', 'cupboard', 'கார்பெண்டர்', 'கதவு'],
  'clean': ['clean', 'cleaning', 'maid', 'sweep', 'சுத்தம்', 'கிளீனிங்'],
  'paint': ['paint', 'painter', 'painting', 'பெயிண்ட்'],
  'water': ['water', 'purifier', 'தண்ணீர்'],
};

const Map<String, List<String>> _svcStems = {
  'electric': ['electric', 'எலக்ட்ரீ', 'மின்'],
  'plumb': ['plumb', 'பிளம்'],
  'ac': [' ac ', 'fridge', 'refriger', 'ஏசி', 'ஃபிரி', 'பிரிட்ஜ்'],
  'carpent': ['carpent', 'கார்பெண்'],
  'clean': ['clean', 'சுத்த', 'கிளீன்'],
  'paint': ['paint', 'பெயிண்'],
  'water': ['water', 'purifier', 'தண்ணீர்'],
};

class AssistantEngine {
  AssistantEngine._();
  static final AssistantEngine instance = AssistantEngine._();

  Map<String, dynamic>? _rides;
  DateTime? _ridesAt;
  Map<String, dynamic>? _hs;
  DateTime? _hsAt;
  List<Map<String, dynamic>>? _jobs;
  DateTime? _jobsAt;

  // ------------------------------------------------------------------ helpers

  static bool _fresh(DateTime? at) => at != null && DateTime.now().difference(at).inMinutes < 5;

  String _t(Map<String, dynamic> m, String en, String ta) {
    final x = asStr(m[ta]);
    return app.lang == 'ta' && x.isNotEmpty ? x : asStr(m[en]);
  }

  AsMsg _msg(String text, {List<AsCard> cards = const <AsCard>[], List<AsAction> actions = const <AsAction>[], List<String> chips = const <String>[]}) {
    return AsMsg(id: DateTime.now().millisecondsSinceEpoch + 1, user: false, text: text, cards: cards, actions: actions, chips: chips);
  }

  Map<String, List<String>> _words() {
    final m = <String, List<String>>{for (final e in _kw.entries) e.key: List<String>.of(e.value)};
    final extra = repo.settings['Assistant.Words'] ?? '';
    for (final part in extra.split(';')) {
      final i = part.indexOf('=');
      if (i <= 0) continue;
      final k = part.substring(0, i).trim();
      final ws = <String>[];
      for (final w in part.substring(i + 1).split(',')) {
        final x = asNorm(w);
        if (x.isNotEmpty) ws.add(x);
      }
      m.putIfAbsent(k, () => <String>[]).addAll(ws);
    }
    return m;
  }

  /// Suggested questions (also the first buttons the person sees).
  List<String> suggestions() {
    final towns = <String>[];
    if (repo.hasData) {
      for (final p in repo.servedPlaces('')) {
        if (p.type == 'Town' && !p.nameEn.toLowerCase().contains('aruppukottai')) towns.add(p.name(app.lang));
        if (towns.length >= 2) break;
      }
    }
    final a = towns.isNotEmpty ? towns[0] : app.tr('Madurai', 'மதுரை');
    final b = towns.length > 1 ? towns[1] : app.tr('Chennai', 'சென்னை');
    return [
      app.tr('Next bus to $a', '$a பஸ்'),
      app.tr('Train to $b', '$b ரயில்'),
      app.tr('Auto number', 'ஆட்டோ நம்பர்'),
      app.tr('Electrician needed', 'எலக்ட்ரீஷியன் வேணும்'),
      app.tr('Jobs today', 'இன்றைய வேலைகள்'),
      app.tr("Today's news", 'இன்றைய செய்திகள்'),
    ];
  }

  AsMsg welcome() {
    return AsMsg(
      id: 0,
      user: false,
      text: app.tr(
        'Hi! I am your Aruppukottai assistant. I can find Bus and Train timings, Local Rides (auto) numbers, Home Service technicians, Jobs and News for you. Just ask, in Tamil or English.',
        'வணக்கம்! நான் உங்கள் அருப்புக்கோட்டை உதவியாளர். பஸ், ரயில் நேரங்கள், ஆட்டோ எண்கள், வீட்டு சேவை பணியாளர்கள், வேலைகள், செய்திகள் எல்லாம் தேடித் தருவேன். தமிழிலோ ஆங்கிலத்திலோ கேளுங்கள்.',
      ),
      chips: suggestions(),
    );
  }

  AsMsg _outOfScope() => _msg(
        app.tr(
          'Sorry, I can only help with the services inside this app: Bus & Train timings, Local Rides, Home Services, Jobs and News. Please ask about one of these.',
          'மன்னிக்கவும், இந்த app-ல் உள்ள சேவைகளைப் பற்றி மட்டுமே என்னால் உதவ முடியும்: பஸ் & ரயில் நேரங்கள், உள்ளூர் வாகனங்கள், வீட்டு சேவைகள், வேலைகள், செய்திகள். இவற்றில் ஒன்றைக் கேளுங்கள்.',
        ),
        chips: suggestions(),
      );

  AsMsg _failed(Object e) => _msg(
        app.tr('I could not get the data now (${BusApi.friendly(e)}). Please check the internet and try again.',
            'இப்போது தகவலைப் பெற முடியவில்லை (${BusApi.friendly(e)}). இணைய இணைப்பைப் பார்த்து மீண்டும் முயற்சிக்கவும்.'),
      );

  AsAction _open(String key, String en, String ta) => AsAction(app.tr(en, ta), {'t': 'module', 'key': key});

  // ------------------------------------------------------------------ main entry

  Future<AsMsg> answer(String question) async {
    try {
      final n = asNorm(question);
      if (n.isEmpty) return _outOfScope();
      final toks = asTokens(n);
      final kw = _words();
      bool has(String k) => asHas(n, toks, kw[k] ?? const <String>[]);

      if (has('rides')) return await _rides_(n, toks);
      if (has('jobs')) return await _jobs_(n, toks, kw);
      if (has('services')) return await _services(n, toks, kw);
      if (has('train')) return await _train(n, toks);
      if (has('bus')) return await _bus(n, toks);
      if (has('news')) return await _news(n, toks, kw);
      if (has('greet') && toks.length <= 4) {
        return _msg(app.tr('Hello! What would you like to know?', 'வணக்கம்! என்ன தெரிந்துகொள்ள வேண்டும்?'), chips: suggestions());
      }
      if (has('thanks')) return _msg(app.tr('You are welcome! Ask me anything about the app services.', 'நன்றி! ஆப் சேவைகள் பற்றி எப்போது வேண்டுமானாலும் கேளுங்கள்.'));
      if (has('help')) return welcome();
      if (has('serviceWeak')) return await _services(n, toks, kw);
      // only a town name, like "madurai"  ->  treat as a bus question
      if (repo.hasData) {
        final hits = asFindPlaces(n, toks, _busCands());
        if (hits.isNotEmpty && toks.length <= 4) return await _bus(n, toks);
      }
      return _outOfScope();
    } catch (e) {
      return _failed(e);
    }
  }

  // ------------------------------------------------------------------ BUS

  List<AsCand> _busCands() => [for (final p in repo.servedPlaces('')) AsCand(p.id, [p.nameEn, p.nameTa], pri: p.type == 'Town' || p.type == 'Village')];

  int? _homePlace() {
    for (final p in repo.servedPlaces('')) {
      if (p.nameEn.toLowerCase().contains('aruppukottai') && (p.type == 'Town' || p.type == 'Village')) return p.id;
    }
    for (final p in repo.servedPlaces('')) {
      if (p.nameEn.toLowerCase().contains('aruppukottai')) return p.id;
    }
    return null;
  }

  AsCard _busCard(BusResult r, DateTime date, int from, int? to, {bool showTo = false}) {
    final op = app.lang == 'ta' && r.route.operatorTa.isNotEmpty ? r.route.operatorTa : r.route.operatorEn;
    final meta = <String>[fmtDur(r.durationMin), fmtFare(r.fare)].where((e) => e.isNotEmpty).join(' • ');
    final sub = <String>[if (r.route.routeNo.isNotEmpty) r.route.routeNo, if (showTo) repo.placeName(r.toPlaceId), if (op.isNotEmpty) op].join(' • ');
    return AsCard(
      kind: 'bus',
      title: '${fmtClock(r.departsMin)} → ${fmtClock(r.arrivesMin)}',
      sub: sub,
      meta: meta,
      badge: r.status == 'OnTime' ? '' : r.status,
      action: {'t': 'route', 'routeId': r.route.id, 'tripId': r.trip.id, 'date': date.toIso8601String(), 'from': from, 'to': to ?? r.toPlaceId},
    );
  }

  Future<AsMsg> _bus(String n, List<AsTok> toks) async {
    if (!repo.hasData) {
      try {
        await repo.autoSync();
      } catch (_) {}
    }
    if (!repo.hasData) {
      return _msg(app.tr('The bus timetable is not downloaded yet. Please open Bus Timings once with internet.', 'பஸ் நேர அட்டவணை இன்னும் பதிவிறக்கம் ஆகவில்லை. இணையத்துடன் ஒருமுறை பஸ் நேரங்கள் பகுதியைத் திறக்கவும்.'));
    }
    final hits = asFindPlaces(n, toks, _busCands());
    final home = _homePlace();
    if (hits.isEmpty) {
      final chips = <String>[];
      for (final p in repo.servedPlaces('')) {
        if (p.type == 'Town' && p.id != home) chips.add(app.tr('Bus to ${p.name(app.lang)}', '${p.name(app.lang)} பஸ்'));
        if (chips.length >= 6) break;
      }
      return _msg(app.tr('Which town do you want the bus for? For example: "Madurai bus" or "Sivakasi to Madurai".', 'எந்த ஊருக்கு பஸ் வேண்டும்? எ.கா: "மதுரை பஸ்" அல்லது "சிவகாசி மதுரை".'), chips: chips);
    }
    final pair = asPair(n, hits, home);
    final from = pair[0];
    final to = pair[1];
    final now = DateTime.now();
    var date = dayOnly(now);
    if (asHas(n, toks, ['tomorrow', 'naalai', 'nalai', 'நாளை'])) date = date.add(const Duration(days: 1));
    int? lo;
    int? hi;
    if (asHas(n, toks, ['morning', 'kaalai', 'காலை'])) {
      lo = 240;
      hi = 720;
    } else if (asHas(n, toks, ['afternoon', 'mathiyam', 'மதியம்'])) {
      lo = 720;
      hi = 1020;
    } else if (asHas(n, toks, ['evening', 'maalai', 'மாலை'])) {
      lo = 960;
      hi = 1200;
    } else if (asHas(n, toks, ['night', 'iravu', 'இரவு'])) {
      lo = 1200;
      hi = 1440;
    }
    final wantAll = asHas(n, toks, ['all', 'full', 'ellam', 'எல்லாம்', 'முழு']);
    final isToday = sameDay(date, now);
    final int? after = (isToday && lo == null && !wantAll) ? now.hour * 60 + now.minute : null;
    if (from == null) {
      return _msg(app.tr('Please tell me the town you are travelling from.', 'எங்கிருந்து பயணம் என்று சொல்லுங்கள்.'));
    }
    final fromName = repo.placeName(from);

    // only the starting place: buses leaving from there
    if (to == null) {
      var dep = repo.departures(placeId: from, date: date, afterMin: after);
      if (lo != null && hi != null) dep = dep.where((r) => r.departsMin >= lo! && r.departsMin < hi!).toList();
      if (dep.isEmpty) {
        return _msg(app.tr('No more buses from $fromName for this time.', '$fromName-ல் இருந்து இந்த நேரத்துக்கு பஸ் இல்லை.'));
      }
      return _msg(
        app.tr('Buses leaving $fromName (${fmtDate(date)}):', '$fromName-ல் இருந்து புறப்படும் பஸ்கள் (${fmtDate(date)}):'),
        cards: [for (final r in dep.take(6)) _busCard(r, date, from, null, showTo: true)],
        actions: [_open('bus', 'Open Bus Timings', 'பஸ் நேரங்களைத் திற')],
      );
    }

    final toName = repo.placeName(to);
    var res = repo.search(fromId: from, toId: to, date: date, afterMin: after);
    if (lo != null && hi != null) res = res.where((r) => r.departsMin >= lo! && r.departsMin < hi!).toList();
    var shownDate = date;
    var note = '';
    if (res.isEmpty && after != null) {
      final tomorrow = date.add(const Duration(days: 1));
      final t = repo.search(fromId: from, toId: to, date: tomorrow);
      if (t.isNotEmpty) {
        res = t;
        shownDate = tomorrow;
        note = app.tr('No more buses today. Tomorrow\'s buses:\n', 'இன்று இனி பஸ் இல்லை. நாளைய பஸ்கள்:\n');
      }
    }
    final allAction = AsAction(app.tr('All buses', 'அனைத்து பஸ்கள்'), {'t': 'bus', 'from': from, 'to': to, 'date': shownDate.toIso8601String()});
    if (res.isEmpty) {
      return _msg(
        app.tr('I could not find a direct bus from $fromName to $toName.', '$fromName → $toName நேரடி பஸ் எதுவும் கிடைக்கவில்லை.'),
        actions: [allAction],
      );
    }
    return _msg(
      '$note${app.tr('Buses $fromName → $toName (${fmtDate(shownDate)}): ${res.length} found', '$fromName → $toName பஸ்கள் (${fmtDate(shownDate)}): ${res.length}')}',
      cards: [for (final r in res.take(5)) _busCard(r, shownDate, from, to)],
      actions: res.length > 5 ? [allAction] : [allAction],
    );
  }

  // ------------------------------------------------------------------ TRAIN

  Future<AsMsg> _train(String n, List<AsTok> toks) async {
    if (!trainRepo.hasData) await trainRepo.load();
    if (!trainRepo.hasData) {
      return _msg(app.tr('Train timings are not available now. Please try again in a moment.', 'ரயில் நேரங்கள் இப்போது கிடைக்கவில்லை. சிறிது நேரம் கழித்து முயற்சிக்கவும்.'));
    }
    final cands = <AsCand>[];
    for (final s in trainRepo.stations) {
      final id = tInt(s['stationId']);
      if (id == null) continue;
      cands.add(AsCand(id, [tS(s['nameEn']), tS(s['nameTa']), tS(s['code'])], pri: true));
    }
    final hits = asFindPlaces(n, toks, cands);
    if (hits.isEmpty) {
      final chips = <String>[];
      for (final s in trainRepo.stations) {
        final id = tInt(s['stationId']);
        if (id == null || id == trainRepo.homeId) continue;
        final nm = tT(s, 'nameEn', 'nameTa');
        chips.add(app.tr('Train to $nm', '$nm ரயில்'));
        if (chips.length >= 6) break;
      }
      return _msg(app.tr('Which station? For example: "Train to Chennai" or "Madurai to Chennai train".', 'எந்த ஊருக்கு ரயில்? எ.கா: "சென்னை ரயில்" அல்லது "மதுரை சென்னை ரயில்".'), chips: chips);
    }
    final pair = asPair(n, hits, trainRepo.homeId);
    final from = pair[0];
    final to = pair[1];
    final now = DateTime.now();
    var date = tDayOnly(now);
    if (asHas(n, toks, ['tomorrow', 'naalai', 'nalai', 'நாளை'])) date = date.add(const Duration(days: 1));
    if (from == null) return _msg(app.tr('Please tell me the station you start from.', 'எந்த நிலையத்திலிருந்து என்று சொல்லுங்கள்.'));
    final fromName = trainRepo.name(from);
    if (to == null) {
      return _msg(
        app.tr('Trains at $fromName station:', '$fromName நிலைய ரயில்கள்:'),
        actions: [AsAction(app.tr('Open $fromName board', '$fromName ரயில் பலகை'), {'t': 'trainBoard', 'station': from, 'date': date.toIso8601String()})],
      );
    }
    final toName = trainRepo.name(to);
    final rows = tRows(await BusApi.get('/train/search?fromId=$from&toId=$to'));
    List<Map<String, dynamic>> pick(DateTime d, {String? afterHhmm}) {
      final l = [for (final t in rows) if (tRunsOn(tS(t['runDays']), d, tInt(t['fromDay']) ?? 1)) t];
      l.sort((a, b) => tS(a['fromDep']).compareTo(tS(b['fromDep'])));
      if (afterHhmm == null) return l;
      return [for (final t in l) if (tS(t['fromDep']).compareTo(afterHhmm) >= 0) t];
    }

    final nowHm = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    var shown = date;
    var list = pick(date, afterHhmm: sameDay(date, now) ? nowHm : null);
    var note = '';
    if (list.isEmpty && sameDay(date, now)) {
      final tm = date.add(const Duration(days: 1));
      final l2 = pick(tm);
      if (l2.isNotEmpty) {
        list = l2;
        shown = tm;
        note = app.tr('No more trains today. Tomorrow\'s trains:\n', 'இன்று இனி ரயில் இல்லை. நாளைய ரயில்கள்:\n');
      }
    }
    final act = AsAction(app.tr('All trains', 'அனைத்து ரயில்கள்'), {'t': 'trainResults', 'from': from, 'to': to, 'date': shown.toIso8601String()});
    if (list.isEmpty) {
      return _msg(app.tr('I could not find a direct train from $fromName to $toName.', '$fromName → $toName நேரடி ரயில் எதுவும் கிடைக்கவில்லை.'), actions: [act]);
    }
    final cards = <AsCard>[];
    for (final t in list.take(5)) {
      final km = tInt(t['distanceKm']);
      final meta = <String>[tDur(tInt(t['durationMin'])), if (km != null && km > 0) '$km km'].where((e) => e.isNotEmpty).join(' • ');
      cards.add(AsCard(
        kind: 'train',
        title: '${tS(t['fromDep'])} → ${tS(t['toArr'])}',
        sub: '${tS(t['trainNo'])} • ${tT(t, 'nameEn', 'nameTa')}',
        meta: meta,
        badge: tS(t['trainType']),
        action: {'t': 'trainResults', 'from': from, 'to': to, 'date': shown.toIso8601String()},
      ));
    }
    return _msg('$note${app.tr('Trains $fromName → $toName (${tFmtDate(shown)}): ${list.length} found', '$fromName → $toName ரயில்கள் (${tFmtDate(shown)}): ${list.length}')}', cards: cards, actions: [act]);
  }

  // ------------------------------------------------------------------ LOCAL RIDES

  /// Words of the question that are really about the place / name (not about the topic itself).
  List<String> _searchWords(List<AsTok> toks, Map<String, List<String>> kw) {
    final topic = <String>{};
    for (final e in kw.entries) {
      for (final w in e.value) {
        for (final p in w.split(' ')) {
          topic.add(p);
        }
      }
    }
    final out = <String>[];
    for (final t in toks) {
      if (t.t.length < 3 || _stop.contains(t.t) || topic.contains(t.t)) continue;
      out.add(t.t);
    }
    return out;
  }

  /// How well does [hay] match these [words]?  (spelling-tolerant for English letters)
  int _score(String hay, List<String> words) {
    final keys = <String>{for (final t in hay.split(' ')) if (!asIsTamil(t) && t.isNotEmpty) asKey(t)};
    var s = 0;
    for (final w in words) {
      if (hay.contains(w)) {
        s += 2;
      } else if (!asIsTamil(w) && asKey(w).length >= 3 && keys.contains(asKey(w))) {
        s += 1;
      }
    }
    return s;
  }

  String _hay(Map<String, dynamic> m) => asNorm([for (final v in m.values) if (v is String) v].join(' '));

  Future<AsMsg> _rides_(String n, List<AsTok> toks) async {
    if (!_fresh(_ridesAt) || _rides == null) {
      _rides = await BusApi.get('/rides/home') as Map<String, dynamic>;
      _ridesAt = DateTime.now();
    }
    final stands = asRows(_rides!['stands']);
    final contacts = asRows(_rides!['contacts']);
    final words = _searchWords(toks, _words());
    final wantLoad = asHas(n, toks, ['load', 'lorry', 'லோடு']);
    final wantTri = asHas(n, toks, ['tricycle', 'tri', 'cycle', 'முச்சக்கர']);

    var cs = contacts;
    if (wantLoad || wantTri) {
      final want = wantLoad ? 'load' : 'tricycle';
      cs = [for (final c in contacts) if (asStr(c['category']) == want) c];
    } else {
      cs = [for (final c in contacts) if (asStr(c['category']) == 'auto') c];
    }
    final openAct = _open('parcel', 'Open Local Rides', 'உள்ளூர் வாகனங்களைத் திற');

    AsCard standCard(Map<String, dynamic> s) {
      final sid = asStr(s['standId']);
      final count = [for (final c in contacts) if (asStr(c['category']) == 'auto' && asStr(c['standId']) == sid) c].length;
      return AsCard(
        kind: 'rides',
        title: _t(s, 'nameEn', 'nameTa'),
        sub: [_t(s, 'areaEn', 'areaTa'), _t(s, 'landmarkEn', 'landmarkTa')].where((e) => e.isNotEmpty).join(' • '),
        meta: count > 0 ? app.tr('$count drivers', '$count ஓட்டுநர்கள்') : '',
        action: {'t': 'module', 'key': 'parcel'},
      );
    }

    AsCard contactCard(Map<String, dynamic> c) => AsCard(
          kind: 'rides',
          title: _t(c, 'nameEn', 'nameTa'),
          sub: [asStr(c['vehicleNo']), _t(c, 'areaTagEn', 'areaTagTa'), _t(c, 'addressEn', 'addressTa')].where((e) => e.isNotEmpty).join(' • '),
          badge: asStr(c['category']) == 'load' ? app.tr('Load', 'லோடு') : (asStr(c['category']) == 'tricycle' ? app.tr('Tri-cycle', 'முச்சக்கரம்') : app.tr('Auto', 'ஆட்டோ')),
          phone: asStr(c['phone']),
        );

    if (words.isEmpty && (wantLoad || wantTri)) {
      if (cs.isEmpty) return _msg(app.tr('No drivers are listed yet in this group.', 'இந்த பிரிவில் இன்னும் ஓட்டுநர்கள் இல்லை.'), actions: [openAct]);
      return _msg(app.tr('Drivers:', 'ஓட்டுநர்கள்:'), cards: [for (final c in cs.take(6)) contactCard(c)], actions: [openAct]);
    }
    if (words.isEmpty) {
      final top = stands.take(4).toList();
      return _msg(
        app.tr('Local autos and carriers. Tell me an area (like "auto Gandhi Nagar") to get driver numbers.', 'உள்ளூர் ஆட்டோ & வாகனங்கள். ஓட்டுநர் எண் வேண்டுமானால் பகுதியைச் சொல்லுங்கள் (எ.கா: "காந்தி நகர் ஆட்டோ").'),
        cards: [for (final s in top) standCard(s)],
        actions: [openAct],
      );
    }
    final scoredC = <MapEntry<Map<String, dynamic>, int>>[for (final c in cs) MapEntry(c, _score(_hay(c), words))];
    final scoredS = <MapEntry<Map<String, dynamic>, int>>[for (final s in stands) MapEntry(s, _score(_hay(s), words))];
    scoredC.removeWhere((e) => e.value <= 0);
    scoredS.removeWhere((e) => e.value <= 0);
    scoredC.sort((a, b) => b.value.compareTo(a.value));
    scoredS.sort((a, b) => b.value.compareTo(a.value));
    if (scoredC.isEmpty && scoredS.isEmpty) {
      final chips = <String>[for (final s in stands.take(5)) app.tr('Auto at ${_t(s, 'nameEn', 'nameTa')}', '${_t(s, 'nameEn', 'nameTa')} ஆட்டோ')];
      return _msg(app.tr('I could not find a stand or driver for "${words.join(' ')}". Try one of these:', '"${words.join(' ')}" பகுதியில் ஸ்டாண்ட் / ஓட்டுநர் கிடைக்கவில்லை. இவற்றில் ஒன்றை முயற்சிக்கவும்:'), chips: chips, actions: [openAct]);
    }
    return _msg(
      app.tr('Found for "${words.join(' ')}":', '"${words.join(' ')}" தேடலில் கிடைத்தவை:'),
      cards: [
        for (final e in scoredS.take(2)) standCard(e.key),
        for (final e in scoredC.take(5)) contactCard(e.key),
      ],
      actions: [openAct],
    );
  }

  // ------------------------------------------------------------------ HOME SERVICES

  Future<AsMsg> _services(String n, List<AsTok> toks, Map<String, List<String>> kw) async {
    if (!_fresh(_hsAt) || _hs == null) {
      _hs = await BusApi.get('/homeservices/home') as Map<String, dynamic>;
      _hsAt = DateTime.now();
    }
    final cats = asRows(_hs!['categories']);
    final openAct = _open('services', 'Open Home Services', 'வீட்டு சேவைகளைத் திற');
    final stems = <String>{};
    for (final e in _svcWords.entries) {
      if (asHas(n, toks, e.value)) stems.addAll(_svcStems[e.key] ?? const <String>[]);
    }
    final words = _searchWords(toks, kw);
    final matched = <Map<String, dynamic>>[];
    for (final c in cats) {
      final hay = ' ${asNorm('${asStr(c['nameEn'])} ${asStr(c['nameTa'])} ${asStr(c['descEn'])} ${asStr(c['descTa'])}')} ';
      var ok = false;
      for (final s in stems) {
        if (hay.contains(s)) ok = true;
      }
      if (!ok) {
        for (final w in words) {
          if (w.length >= 4 && hay.contains(w)) ok = true;
        }
      }
      if (ok) matched.add(c);
    }
    if (matched.isEmpty) {
      final chips = <String>[for (final c in cats.take(6)) app.tr('${_t(c, 'nameEn', 'nameTa')} needed', '${_t(c, 'nameEn', 'nameTa')} வேணும்')];
      return _msg(app.tr('Which service do you need? Pick one:', 'எந்த சேவை வேண்டும்? ஒன்றைத் தேர்ந்தெடுங்கள்:'), chips: chips, actions: [openAct]);
    }
    final cards = <AsCard>[];
    final names = <String>[];
    for (final c in matched.take(2)) {
      final id = asStr(c['categoryId']);
      final cname = _t(c, 'nameEn', 'nameTa');
      names.add(cname);
      final r = await BusApi.get('/homeservices/categories/$id/techs') as Map<String, dynamic>;
      for (final t in asRows(r['techs']).take(3)) {
        final exp = asStr(t['expYears']);
        final km = asStr(t['distanceKm']);
        final price = asStr(t['startingPrice']);
        cards.add(AsCard(
          kind: 'service',
          title: _t(t, 'nameEn', 'nameTa'),
          sub: [cname, if (exp.isNotEmpty && exp != '0') app.tr('$exp yrs exp', '$exp ஆண்டு அனுபவம்'), _t(t, 'addressEn', 'addressTa')].where((e) => e.isNotEmpty).join(' • '),
          meta: [if (km.isNotEmpty && km != '0') '$km km', if (price.isNotEmpty && price != '0') app.tr('from ₹$price', '₹$price முதல்')].join(' • '),
          badge: t['isVerified'] == true ? app.tr('Verified', 'சரிபார்க்கப்பட்டது') : '',
          phone: asStr(t['phone']),
          action: {'t': 'module', 'key': 'services'},
        ));
      }
    }
    if (cards.isEmpty) {
      return _msg(app.tr('No technicians are listed yet for ${names.join(', ')}.', '${names.join(', ')} சேவைக்கு இன்னும் பணியாளர்கள் இல்லை.'), actions: [openAct]);
    }
    return _msg(app.tr('${names.join(' & ')} technicians near you:', '${names.join(' & ')} பணியாளர்கள்:'), cards: cards, actions: [openAct]);
  }

  // ------------------------------------------------------------------ JOBS

  Future<AsMsg> _jobs_(String n, List<AsTok> toks, Map<String, List<String>> kw) async {
    if (!_fresh(_jobsAt) || _jobs == null) {
      _jobs = asRows(await BusApi.get('/jobs', query: {'top': '100'}));
      _jobsAt = DateTime.now();
    }
    final all = _jobs!;
    final words = _searchWords(toks, kw);
    var list = all;
    var note = '';
    if (words.isNotEmpty) {
      final m = <MapEntry<Map<String, dynamic>, int>>[
        for (final j in all) MapEntry(j, _score(asNorm('${asStr(j['titleEn'])} ${asStr(j['titleTa'])} ${asStr(j['company'])} ${asStr(j['locationText'])}'), words))
      ];
      m.removeWhere((e) => e.value <= 0);
      m.sort((a, b) => b.value.compareTo(a.value));
      if (m.isNotEmpty) {
        list = [for (final e in m) e.key];
      } else {
        note = app.tr('No job found for "${words.join(' ')}". Latest jobs:\n', '"${words.join(' ')}" வேலை கிடைக்கவில்லை. சமீபத்திய வேலைகள்:\n');
      }
    }
    final act = _open('classifieds', 'All jobs', 'அனைத்து வேலைகள்');
    if (list.isEmpty) return _msg(app.tr('No jobs are listed right now.', 'இப்போது வேலை அறிவிப்புகள் எதுவும் இல்லை.'), actions: [act]);
    final cards = <AsCard>[];
    for (final j in list.take(5)) {
      cards.add(AsCard(
        kind: 'job',
        title: _t(j, 'titleEn', 'titleTa'),
        sub: [asStr(j['company']), asStr(j['locationText'])].where((e) => e.isNotEmpty).join(' • '),
        meta: asStr(j['salaryText']),
        phone: asStr(j['contactPhone']),
        action: {'t': 'job', 'job': j},
      ));
    }
    return _msg('$note${app.tr('Jobs (${list.length}):', 'வேலைகள் (${list.length}):')}', cards: cards, actions: [act]);
  }

  // ------------------------------------------------------------------ NEWS

  Future<AsMsg> _news(String n, List<AsTok> toks, Map<String, List<String>> kw) async {
    List<NewsItem> items = <NewsItem>[];
    try {
      items = await repo.fetchNews(top: 20);
    } catch (_) {
      items = repo.news;
    }
    final act = _open('news', 'All news', 'அனைத்து செய்திகள்');
    if (items.isEmpty) return _msg(app.tr('No news available right now.', 'இப்போது செய்திகள் எதுவும் இல்லை.'), actions: [act]);
    final words = _searchWords(toks, kw);
    var list = items;
    if (words.isNotEmpty) {
      final f = [for (final i in items) if (_score(asNorm('${i.title} ${i.titleTa}'), words) > 0) i];
      if (f.isNotEmpty) list = f;
    }
    return _msg(
      app.tr('Latest news:', 'சமீபத்திய செய்திகள்:'),
      cards: [
        for (final i in list.take(5))
          AsCard(kind: 'news', title: i.name(app.lang), sub: i.date, action: i.link.isNotEmpty ? {'t': 'url', 'url': i.link} : {'t': 'module', 'key': 'news'})
      ],
      actions: [act],
    );
  }
}
