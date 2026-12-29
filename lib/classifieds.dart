import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_state.dart';
import 'auth/auth_guard.dart';
import 'bus/bus_api.dart';
import 'new_header.dart';
import 'share_util.dart';
import 'theme.dart';


/// Picks the Tamil or English text of a field (falls back to the other language when empty).
String _pick(Map<String, dynamic> m, String base) {
  final ta = (m['${base}Ta'] ?? '').toString().trim();
  final en = (m['${base}En'] ?? '').toString().trim();
  if (app.lang == 'ta') return ta.isNotEmpty ? ta : en;
  return en.isNotEmpty ? en : ta;
}

String _s(Map<String, dynamic> m, String key) => (m[key] ?? '').toString().trim();

String _empLabel(String e) {
  switch (e) {
    case 'PartTime':
      return app.tr('Part time', 'பகுதி நேரம்');
    case 'Daily':
      return app.tr('Daily wages', 'தினக்கூலி');
    case 'Internship':
      return app.tr('Internship', 'பயிற்சி');
    default:
      return app.tr('Full time', 'முழு நேரம்');
  }
}

String _date(String iso) => iso.length >= 10 ? '${iso.substring(8, 10)}-${iso.substring(5, 7)}-${iso.substring(0, 4)}' : iso;

List<Map<String, dynamic>> _maps(dynamic d) {
  final out = <Map<String, dynamic>>[];
  if (d is List) {
    for (final e in d) {
      if (e is Map) out.add(Map<String, dynamic>.from(e));
    }
  }
  return out;
}

/// The text that is shared for one job (WhatsApp, Facebook ...).
String jobShareText(Map<String, dynamic> j) {
  final b = StringBuffer();
  b.writeln('💼 ${_pick(j, 'title')}');
  final company = _s(j, 'company');
  final place = _s(j, 'locationText');
  if (company.isNotEmpty) b.writeln(company);
  if (place.isNotEmpty) b.writeln('📍 $place');
  final salary = _s(j, 'salaryText');
  if (salary.isNotEmpty) b.writeln('💰 $salary');
  final phone = _s(j, 'contactPhone');
  if (phone.isNotEmpty) b.writeln('📞 $phone');
  final link = _s(j, 'applyUrl');
  if (link.isNotEmpty) b.writeln(link);
  b.writeln();
  b.write(shareFooter());
  return b.toString();
}

/// The text that is shared for one news item.
String newsShareText(String title, String link) {
  final b = StringBuffer();
  b.writeln('📰 $title');
  if (link.isNotEmpty) b.writeln(link);
  b.writeln();
  b.write(shareFooter());
  return b.toString();
}

Future<void> openAddJob(BuildContext context, {Map<String, dynamic>? existing}) async {
  final ok = await requireLogin(
    context,
    whyEn: 'To add a job you must be registered, so we know who sent it. You can still see all jobs as a guest.',
    whyTa: 'வேலையைச் சேர்க்க நீங்கள் பதிவு செய்திருக்க வேண்டும் - யார் அனுப்பினார்கள் என்பது தெரிய வேண்டும். விருந்தினராக வேலைகளைப் பார்க்கலாம்.',
  );
  if (!ok || !context.mounted) return;
  await Navigator.push<bool>(context, MaterialPageRoute<bool>(builder: (_) => AddJobScreen(existing: existing)));
}

Future<void> openMyJobs(BuildContext context) async {
  final ok = await requireLogin(
    context,
    whyEn: 'Please log in to see the jobs you sent.',
    whyTa: 'நீங்கள் அனுப்பிய வேலைகளைப் பார்க்க உள்நுழையுங்கள்.',
  );
  if (!ok || !context.mounted) return;
  await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const MyJobsScreen()));
}


// ---------------------------------------------------------------------------------------------
// Shared look (Nx design)
// ---------------------------------------------------------------------------------------------

Widget _jobBtn(String label, IconData icon, bool primary, VoidCallback onTap) {
  return Material(
    color: Colors.transparent,
    child: Ink(
      height: 58,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: primary ? const LinearGradient(colors: [Color(0xFF2B7BAE), Color(0xFF1B4F80)]) : null,
        color: primary ? null : Colors.white,
        border: primary ? null : Border.all(color: kNxBorder, width: 1.5),
        boxShadow: primary ? const [BoxShadow(color: Color(0x401D5282), blurRadius: 10, offset: Offset(0, 4))] : null,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 24, color: primary ? Colors.white : kNxNavy),
            const SizedBox(width: 8),
            Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(16.5, weight: FontWeight.w800, color: primary ? Colors.white : kNxNavy))),
          ],
        ),
      ),
    ),
  );
}

Widget _jobIcon({double size = 56}) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: kNxSoft, borderRadius: BorderRadius.circular(16)),
      child: Center(
        child: Image.asset(
          'assets/icons/home/jobs.webp',
          width: size - 8,
          height: size - 8,
          fit: BoxFit.contain,
          errorBuilder: (c, e, s) => const Icon(Icons.work_outline_rounded, color: kNxNavy, size: 30),
        ),
      ),
    );

Widget _pill(String text, {Color bg = kNxSoft, Color? fgColor, IconData? icon}) {
  final fg = fgColor ?? kNxNavy;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 4)],
        Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, weight: FontWeight.w700, color: fg))),
      ],
    ),
  );
}

Widget _jobCardBox({required Widget child, EdgeInsets padding = const EdgeInsets.all(16)}) => Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26), border: Border.all(color: kNxBorder, width: 1.4)),
      child: child,
    );

InputDecoration _jobDec({String? hint, IconData? icon}) => InputDecoration(
      hintText: hint,
      hintStyle: ts(15, color: kNxMuted),
      prefixIcon: icon == null ? null : Icon(icon, color: kNxNavy),
      filled: true,
      fillColor: Colors.white,
      counterText: '',
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: kNxBorder, width: 1.4)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: kNxNavy, width: 1.6)),
    );

Widget _jobLabel(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 0, 8),
      child: Text(t, style: ts(16, weight: FontWeight.w700, color: kNxInk)),
    );

Widget _jobGradientButton(String label, bool busy, VoidCallback? onTap) => Material(
      color: Colors.transparent,
      child: Ink(
        height: 60,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(colors: [Color(0xFF2B7BAE), Color(0xFF1B4F80)]),
          boxShadow: const [BoxShadow(color: Color(0x401D5282), blurRadius: 12, offset: Offset(0, 5))],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Center(
            child: busy
                ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.6, color: Colors.white))
                : Text(label, style: ts(19, weight: FontWeight.w800, color: Colors.white)),
          ),
        ),
      ),
    );

// ---------------------------------------------------------------------------------------------
// List
// ---------------------------------------------------------------------------------------------

/// Classifieds - Jobs: filter by type, search, open a job, share, add your own.
class ClassifiedsScreen extends StatefulWidget {
  const ClassifiedsScreen({super.key});

  @override
  State<ClassifiedsScreen> createState() => _ClassifiedsScreenState();
}

class _ClassifiedsScreenState extends State<ClassifiedsScreen> {
  List<Map<String, dynamic>> _jobs = [];
  List<Map<String, dynamic>> _types = [];
  int? _typeId;
  String _query = '';
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _loadCached();
    _load();
  }

  void _loadCached() {
    try {
      final j = app.getString('jobs.json');
      final t = app.getString('jobtypes.json');
      if (j != null) _jobs = _maps(jsonDecode(j));
      if (t != null) _types = _maps(jsonDecode(t));
    } catch (_) {}
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final t = await BusApi.get('/jobs/types');
      final j = await BusApi.get('/jobs', query: {'top': '100'});
      await app.setString('jobtypes.json', jsonEncode(t));
      await app.setString('jobs.json', jsonEncode(j));
      if (!mounted) return;
      setState(() {
        _types = _maps(t);
        _jobs = _maps(j);
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = _jobs.isEmpty;
        _loading = false;
      });
    }
  }

  List<Map<String, dynamic>> get _shown {
    final q = _query.trim().toLowerCase();
    return _jobs.where((j) {
      if (_typeId != null && (j['jobTypeId'] as num?)?.toInt() != _typeId) return false;
      if (q.isNotEmpty) {
        final hay = '${_s(j, 'titleEn')} ${_s(j, 'titleTa')} ${_s(j, 'company')} ${_s(j, 'locationText')}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final list = _shown;
        return Scaffold(
          backgroundColor: kNxBg,
          body: Column(
            children: [
              const NxTopBar(),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 28),
                    children: [
                      NxHero(
                        eyebrow: app.tr('Local updates', 'உள்ளூர் தகவல்கள்'),
                        title: app.tr('Jobs', 'வேலைவாய்ப்பு'),
                        subtitle: app.tr('Local jobs, shops and walk-in interviews', 'உள்ளூர் வேலைகள், கடைகள் மற்றும் நேர்காணல்கள்'),
                        place: app.tr('Aruppukottai', 'அருப்புக்கோட்டை'),
                        asset: 'jobs',
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(flex: 11, child: _jobBtn(app.tr('Add job', 'வேலை சேர்க்க'), Icons.add_rounded, true, () => openAddJob(context))),
                                const SizedBox(width: 12),
                                Expanded(flex: 10, child: _jobBtn(app.tr('My entries', 'என் பதிவுகள்'), Icons.fact_check_outlined, false, () => openMyJobs(context))),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Container(
                              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: kNxBorder, width: 1.4)),
                              child: TextField(
                                onChanged: (v) => setState(() => _query = v),
                                style: ts(16, color: kNxInk),
                                decoration: InputDecoration(
                                  border: InputBorder.none,
                                  hintText: app.tr('Search jobs, shops, places', 'வேலை, கடை, இடம் தேடுங்கள்'),
                                  hintStyle: ts(16, color: kNxMuted),
                                  prefixIcon: const Icon(Icons.search_rounded, color: kNxNavy),
                                  contentPadding: const EdgeInsets.symmetric(vertical: 16),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              height: 48,
                              child: ListView(
                                scrollDirection: Axis.horizontal,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: NxChip(app.tr('All', 'அனைத்தும்'), selected: _typeId == null, onTap: () => setState(() => _typeId = null)),
                                  ),
                                  for (final t in _types)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: NxChip(_pick(t, 'name'),
                                          selected: _typeId == (t['jobTypeId'] as num?)?.toInt(),
                                          onTap: () => setState(() => _typeId = (t['jobTypeId'] as num?)?.toInt())),
                                    ),
                                ],
                              ),
                            ),
                            NxSectionHead(app.tr('Local posts', 'உள்ளூர் பதிவுகள்')),
                            if (list.isEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 40),
                                child: Center(
                                  child: _loading
                                      ? const CircularProgressIndicator()
                                      : Text(
                                          _failed
                                              ? app.tr('Could not load jobs. Pull down to try again.', 'வேலைகளை ஏற்ற முடியவில்லை. கீழே இழுத்து மீண்டும் முயற்சிக்கவும்.')
                                              : app.tr('No jobs here yet.', 'இங்கே வேலைகள் இன்னும் இல்லை.'),
                                          textAlign: TextAlign.center,
                                          style: ts(16, color: kNxMuted),
                                        ),
                                ),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
                                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26), border: Border.all(color: kNxBorder, width: 1.4)),
                                child: Column(
                                  children: [
                                    for (var i = 0; i < list.length; i++) _JobCard(job: list[i], last: i == list.length - 1),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _JobCard extends StatelessWidget {
  final Map<String, dynamic> job;
  final bool last;

  const _JobCard({required this.job, this.last = false});

  @override
  Widget build(BuildContext context) {
    final company = _s(job, 'company');
    final place = _s(job, 'locationText');
    final salary = _s(job, 'salaryText');
    final sub = [company, place].where((e) => e.isNotEmpty).join(' • ');
    final meta = [_empLabel(_s(job, 'employmentType')), if (salary.isNotEmpty) salary, _date(_s(job, 'postedOn'))].where((e) => e.isNotEmpty).join(' • ');
    return Column(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => JobDetailScreen(job: job))),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                _jobIcon(),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_pick(job, 'title'), maxLines: 3, overflow: TextOverflow.ellipsis, style: ts(app.lang == 'ta' ? 16 : 16.5, weight: FontWeight.w700, color: kNxInk, height: 1.3)),
                      if (sub.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13.5, color: kNxMuted)),
                      ],
                      if (meta.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, color: kNxGoldDark, weight: FontWeight.w600)),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: app.tr('Share', 'பகிர்'),
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.share_rounded, size: 22, color: kNxNavy),
                  onPressed: () => showShareSheet(context, text: jobShareText(job), link: _s(job, 'applyUrl')),
                ),
              ],
            ),
          ),
        ),
        if (!last) const NxFadeLine(margin: EdgeInsets.only(left: 70, right: 6)),
      ],
    );
  }
}

// ---------------------------------------------------------------------------------------------
// Detail
// ---------------------------------------------------------------------------------------------

class JobDetailScreen extends StatelessWidget {
  final Map<String, dynamic> job;

  const JobDetailScreen({super.key, required this.job});

  String _digits(String phone) {
    var d = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.length == 10) d = '91$d';
    return d;
  }

  Future<void> _open(BuildContext context, String url) async {
    final messenger = ScaffoldMessenger.of(context);
    var ok = false;
    try {
      ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      ok = false;
    }
    if (!ok) messenger.showSnackBar(SnackBar(content: Text(app.tr('Could not open it.', 'திறக்க முடியவில்லை.'))));
  }

  Widget _row(IconData icon, String label, String value) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: kNxNavy),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: ts(12.5, color: kNxMuted, weight: FontWeight.w700)),
                const SizedBox(height: 1),
                Text(value, style: ts(15.5, weight: FontWeight.w600, color: kNxInk, height: 1.3)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _action(String label, IconData icon, Color a, Color b, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: Ink(
        height: 56,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(colors: [a, b]),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 22),
              const SizedBox(width: 8),
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(16.5, weight: FontWeight.w800, color: Colors.white))),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final phone = _s(job, 'contactPhone');
        final link = _s(job, 'applyUrl');
        final desc = _pick(job, 'description');
        final isAuto = job['isAuto'] == true;
        final cname = _s(job, 'contactName');
        return Scaffold(
          backgroundColor: kNxBg,
          body: Column(
            children: [
              const NxTopBar(),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 30),
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _jobIcon(size: 64),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_pick(job, 'title'), style: ts(app.lang == 'ta' ? 20 : 21, weight: FontWeight.w800, color: kNxInk, height: 1.28)),
                              if (_s(job, 'company').isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(_s(job, 'company'), style: ts(15, color: kNxMuted, weight: FontWeight.w600)),
                              ],
                            ],
                          ),
                        ),
                        NxRoundButton(icon: Icons.share_rounded, onTap: () => showShareSheet(context, text: jobShareText(job), link: link)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (_pick(job, 'typeName').isNotEmpty) _pill(_pick(job, 'typeName')),
                        _pill(_empLabel(_s(job, 'employmentType')), bg: const Color(0xFFFBF3E4), fgColor: kNxGoldDark),
                        if (isAuto) _pill(app.tr('From news', 'செய்தி மூலம்'), bg: const Color(0xFFE8F0FE), fgColor: const Color(0xFF1A56C4)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _jobCardBox(
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 4),
                      child: Column(
                        children: [
                          _row(Icons.currency_rupee, app.tr('Salary', 'சம்பளம்'), _s(job, 'salaryText')),
                          _row(Icons.place_outlined, app.tr('Place', 'இடம்'), _s(job, 'locationText')),
                          _row(Icons.person_outline_rounded, app.tr('Contact person', 'தொடர்புக்கு'), cname),
                          _row(Icons.call_outlined, app.tr('Phone', 'தொலைபேசி'), phone),
                          _row(Icons.schedule, app.tr('Posted on', 'பதிவு செய்த நாள்'), _date(_s(job, 'postedOn'))),
                          _row(Icons.event_busy_outlined, app.tr('Valid till', 'கடைசி நாள்'), _date(_s(job, 'expiresOn'))),
                        ],
                      ),
                    ),
                    if (desc.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _jobCardBox(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(app.tr('Details', 'விவரங்கள்'), style: ts(16.5, weight: FontWeight.w800, color: kNxInk)),
                            const SizedBox(height: 8),
                            Text(desc, style: ts(15.5, color: kNxInk, height: 1.5)),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    if (phone.isNotEmpty)
                      Row(
                        children: [
                          Expanded(child: _action(app.tr('Call', 'அழை'), Icons.call, const Color(0xFF2B7BAE), const Color(0xFF1B4F80), () => _open(context, 'tel:${phone.replaceAll(' ', '')}'))),
                          const SizedBox(width: 12),
                          Expanded(child: _action('WhatsApp', Icons.chat, const Color(0xFF2FD071), const Color(0xFF1AA855), () => _open(context, 'https://wa.me/${_digits(phone)}'))),
                        ],
                      ),
                    if (link.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _jobBtn(isAuto ? app.tr('Open original post', 'மூலச் செய்தியைத் திற') : app.tr('Apply / more details', 'விண்ணப்பிக்க / மேலும்'), Icons.open_in_new_rounded, false, () => _open(context, link)),
                    ],
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: const Color(0xFFFBF3E4), borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0xFFF0E2C6))),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.shield_outlined, color: kNxGoldDark, size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              app.tr('Be careful: never pay money to get a job. Check the employer before you go.',
                                  'கவனம்: வேலை கிடைக்க ஒருபோதும் பணம் செலுத்த வேண்டாம். செல்வதற்கு முன் நிறுவனத்தைச் சரிபார்க்கவும்.'),
                              style: ts(14, color: const Color(0xFF6B4F1D), height: 1.4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------------------------
// Add / change a job
// ---------------------------------------------------------------------------------------------

final RegExp _tamilChars = RegExp(r'[஀-௿]');

class AddJobScreen extends StatefulWidget {
  final Map<String, dynamic>? existing;

  const AddJobScreen({super.key, this.existing});

  @override
  State<AddJobScreen> createState() => _AddJobScreenState();
}

class _AddJobScreenState extends State<AddJobScreen> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _company = TextEditingController();
  final TextEditingController _place = TextEditingController(text: 'அருப்புக்கோட்டை');
  final TextEditingController _salary = TextEditingController();
  final TextEditingController _desc = TextEditingController();
  final TextEditingController _cname = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _link = TextEditingController();
  List<Map<String, dynamic>> _types = [];
  int? _typeId;
  String _emp = 'FullTime';
  bool _saving = false;

  int? get _id => widget.existing == null ? null : (widget.existing!['jobId'] as num?)?.toInt();

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _title.text = _pick(e, 'title');
      _company.text = _s(e, 'company');
      _place.text = _s(e, 'locationText');
      _salary.text = _s(e, 'salaryText');
      _desc.text = _pick(e, 'description');
      _cname.text = _s(e, 'contactName');
      _phone.text = _s(e, 'contactPhone');
      _link.text = _s(e, 'applyUrl');
      _typeId = (e['jobTypeId'] as num?)?.toInt();
      final emp = _s(e, 'employmentType');
      if (emp.isNotEmpty) _emp = emp;
    }
    _loadTypes();
  }

  @override
  void dispose() {
    for (final c in [_title, _company, _place, _salary, _desc, _cname, _phone, _link]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadTypes() async {
    try {
      final cached = app.getString('jobtypes.json');
      if (cached != null && _types.isEmpty) _types = _maps(jsonDecode(cached));
    } catch (_) {}
    if (mounted) setState(() {});
    try {
      final t = _maps(await BusApi.get('/jobs/types'));
      if (!mounted) return;
      setState(() => _types = t);
    } catch (_) {}
  }

  void _msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _save() async {
    final title = _title.text.trim();
    final phone = _phone.text.trim();
    final link = _link.text.trim();
    if (title.isEmpty) {
      _msg(app.tr('Please write the job title.', 'வேலையின் தலைப்பை எழுதுங்கள்.'));
      return;
    }
    if (_typeId == null) {
      _msg(app.tr('Please choose the job type.', 'வேலை வகையைத் தேர்ந்தெடுங்கள்.'));
      return;
    }
    if (phone.isEmpty && link.isEmpty) {
      _msg(app.tr('Give a phone number or an apply link.', 'தொலைபேசி எண் அல்லது இணைப்பைக் கொடுங்கள்.'));
      return;
    }
    // One box for the title and one for the details: they are saved under Tamil or English by the letters used.
    final titleIsTamil = _tamilChars.hasMatch(title);
    final desc = _desc.text.trim();
    final descIsTamil = _tamilChars.hasMatch(desc);
    setState(() => _saving = true);
    try {
      final body = {
        'jobTypeId': _typeId,
        'titleTa': titleIsTamil ? title : '',
        'titleEn': titleIsTamil ? '' : title,
        'company': _company.text.trim(),
        'locationText': _place.text.trim(),
        'salaryText': _salary.text.trim(),
        'employmentType': _emp,
        'descriptionTa': descIsTamil ? desc : '',
        'descriptionEn': descIsTamil ? '' : desc,
        'contactName': _cname.text.trim(),
        'contactPhone': phone,
        'applyUrl': link,
      };
      await BusApi.post(_id == null ? '/jobs/mine' : '/jobs/mine/$_id', body);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.check_circle_rounded, color: Color(0xFF2E7D32), size: 36),
          title: Text(app.tr('Job saved', 'வேலை சேமிக்கப்பட்டது')),
          content: Text(app.tr('Thank you! Your job will appear for everyone after it is approved.',
              'நன்றி! ஒப்புதல் கிடைத்த பிறகு உங்கள் வேலை அனைவருக்கும் தெரியும்.')),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(app.tr('OK', 'சரி')))],
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _msg(BusApi.friendly(e));
      }
    }
  }

  Widget _field(String label, TextEditingController c, {String? hint, int max = 200, int lines = 1, TextInputType? type}) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _jobLabel(label),
          TextField(
            controller: c,
            maxLength: max,
            minLines: lines,
            maxLines: lines == 1 ? 1 : lines + 3,
            keyboardType: type,
            style: ts(16, color: kNxInk),
            decoration: _jobDec(hint: hint),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final editing = _id != null;
    return Scaffold(
      backgroundColor: kNxBg,
      body: Column(
        children: [
          const NxTopBar(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 30),
              children: [
                NxHero(
                  eyebrow: app.tr('Our town', 'நமது ஊர்'),
                  title: editing ? app.tr('Change job', 'வேலையை மாற்று') : app.tr('Add job', 'வேலை சேர்க்க'),
                  subtitle: app.tr('Share useful job information with our town.', 'நம் ஊருக்குப் பயனுள்ள தகவலைப் பகிருங்கள்.'),
                  place: app.tr('Aruppukottai', 'அருப்புக்கோட்டை'),
                  asset: 'jobs',
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(color: const Color(0xFFFBF3E4), borderRadius: BorderRadius.circular(24), border: Border.all(color: const Color(0xFFF0E2C6))),
                        child: Text(
                          app.tr('Your job is saved first. It is shown to everyone only after approval.',
                              'உங்கள் வேலை முதலில் சேமிக்கப்படும். ஒப்புதலுக்குப் பிறகே அனைவருக்கும் தெரியும்.'),
                          style: ts(15, color: const Color(0xFF6B4F1D), height: 1.4),
                        ),
                      ),
                      NxSectionHead(app.tr('Job details', 'வேலை விவரம்')),
                      _jobLabel(app.tr('Job type', 'வேலை வகை')),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: kNxBorder, width: 1.4)),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            value: _types.any((t) => (t['jobTypeId'] as num?)?.toInt() == _typeId) ? _typeId : null,
                            isExpanded: true,
                            iconEnabledColor: kNxNavy,
                            hint: Text(app.tr('Choose', 'தேர்ந்தெடுங்கள்'), style: ts(16, color: kNxMuted)),
                            items: [
                              for (final t in _types)
                                DropdownMenuItem<int>(
                                  value: (t['jobTypeId'] as num?)?.toInt(),
                                  child: Text(_pick(t, 'name'), overflow: TextOverflow.ellipsis, style: ts(16, color: kNxInk)),
                                ),
                            ],
                            onChanged: (v) => setState(() => _typeId = v),
                          ),
                        ),
                      ),
                      _field(app.tr('Job title', 'வேலை தலைப்பு'), _title, hint: app.tr('Example: Shop assistant', 'எ.கா: கடை உதவியாளர்')),
                      _field(app.tr('Shop / company name', 'கடை / நிறுவனத்தின் பெயர்'), _company),
                      _field(app.tr('Place', 'இடம்'), _place),
                      _field(app.tr('Salary (optional)', 'சம்பளம் (விருப்பம்)'), _salary, max: 100, hint: app.tr('12,000 per month', 'மாதம் 12,000')),
                      NxSectionHead(app.tr('Work type', 'பணி விவரங்கள்')),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final e in const ['FullTime', 'PartTime', 'Daily', 'Internship'])
                            NxChip(_empLabel(e), selected: _emp == e, onTap: () => setState(() => _emp = e)),
                        ],
                      ),
                      _field(app.tr('Details (optional)', 'விவரங்கள் (விருப்பம்)'), _desc,
                          max: 2000, lines: 3, hint: app.tr('Qualification, timing, how to apply', 'தகுதி, நேரம், எப்படி விண்ணப்பிப்பது')),
                      NxSectionHead(app.tr('Contact', 'தொடர்புக்கு')),
                      _field(app.tr('Contact person', 'தொடர்பு கொள்ள வேண்டியவர்'), _cname, max: 100),
                      _field(app.tr('Contact phone', 'தொலைபேசி எண்'), _phone, max: 20, type: TextInputType.phone),
                      _field(app.tr('Apply link (optional)', 'விண்ணப்ப இணைப்பு (விருப்பம்)'), _link, hint: 'https://...', type: TextInputType.url),
                      const SizedBox(height: 22),
                      _jobGradientButton(app.tr('Save', 'சேமி'), _saving, _saving ? null : _save),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------
// My jobs
// ---------------------------------------------------------------------------------------------

class MyJobsScreen extends StatefulWidget {
  const MyJobsScreen({super.key});

  @override
  State<MyJobsScreen> createState() => _MyJobsScreenState();
}

class _MyJobsScreenState extends State<MyJobsScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await BusApi.get('/jobs/mine');
      if (!mounted) return;
      setState(() {
        _items = _maps(d);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = BusApi.friendly(e);
        _loading = false;
      });
    }
  }

  Widget _chip(String status) {
    late Color bg;
    late Color fg;
    late String text;
    switch (status) {
      case 'Approved':
        bg = const Color(0xFFE6F6EA);
        fg = const Color(0xFF1B7A3A);
        text = app.tr('Approved', 'ஒப்புதல் கிடைத்தது');
        break;
      case 'Rejected':
        bg = const Color(0xFFFDE8E8);
        fg = const Color(0xFFB3261E);
        text = app.tr('Not approved', 'ஒப்புதல் இல்லை');
        break;
      default:
        bg = const Color(0xFFFFF1D6);
        fg = const Color(0xFF9A5B00);
        text = app.tr('Waiting for approval', 'ஒப்புதலுக்காக காத்திருக்கிறது');
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Text(text, style: ts(12.5, weight: FontWeight.w800, color: fg)),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget msg(String text) => Padding(padding: const EdgeInsets.only(top: 50), child: Center(child: Text(text, textAlign: TextAlign.center, style: ts(16, color: kNxMuted))));
    return Scaffold(
      backgroundColor: kNxBg,
      floatingActionButton: FloatingActionButton(
        backgroundColor: kNxNavy,
        foregroundColor: Colors.white,
        onPressed: () async {
          await openAddJob(context);
          if (mounted) _load();
        },
        child: const Icon(Icons.add_rounded, size: 30),
      ),
      body: Column(
        children: [
          const NxTopBar(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                children: [
                  NxSectionHead(app.tr('My jobs', 'நான் அனுப்பிய வேலைகள்'), size: 22, padding: const EdgeInsets.fromLTRB(0, 8, 0, 14)),
                  if (_loading)
                    const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: CircularProgressIndicator()))
                  else if (_error != null)
                    msg(_error!)
                  else if (_items.isEmpty)
                    msg(app.tr('You have not sent any job yet.', 'நீங்கள் இன்னும் வேலை எதுவும் அனுப்பவில்லை.'))
                  else
                    for (final j in _items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(26),
                          onTap: () async {
                            await openAddJob(context, existing: j);
                            if (mounted) _load();
                          },
                          child: _jobCardBox(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_pick(j, 'title'), maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(16.5, weight: FontWeight.w700, color: kNxInk, height: 1.3)),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    _chip(_s(j, 'status')),
                                    const Spacer(),
                                    const Icon(Icons.edit_outlined, size: 20, color: kNxNavy),
                                  ],
                                ),
                                if (_s(j, 'status') == 'Rejected' && _s(j, 'reviewNote').isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(_s(j, 'reviewNote'), style: ts(13.5, color: kNxMuted)),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
