import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'app_state.dart';
import 'auth/auth_guard.dart';
import 'bus/bus_api.dart';
import 'bus/bus_repo.dart';
import 'new_header.dart';
import 'theme.dart';

/// Opens the "add news" page. Guests are asked to register first.
Future<void> openAddNews(BuildContext context, {Map<String, dynamic>? existing}) async {
  final ok = await requireLogin(
    context,
    whyEn: 'To add news you must be registered, so we know who sent it. You can still read all news as a guest.',
    whyTa: 'செய்தியைச் சேர்க்க நீங்கள் பதிவு செய்திருக்க வேண்டும் - யார் அனுப்பினார்கள் என்பது தெரிய வேண்டும். விருந்தினராக செய்திகளைப் படிக்கலாம்.',
  );
  if (!ok || !context.mounted) return;
  await Navigator.push<bool>(context, MaterialPageRoute<bool>(builder: (_) => AddNewsScreen(existing: existing)));
}

Future<void> openMyNews(BuildContext context) async {
  final ok = await requireLogin(
    context,
    whyEn: 'Please log in to see the news you sent.',
    whyTa: 'நீங்கள் அனுப்பிய செய்திகளைப் பார்க்க உள்நுழையுங்கள்.',
  );
  if (!ok || !context.mounted) return;
  await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const MyNewsScreen()));
}

/// Add a news item, or change one you sent earlier. It is only saved; it appears for everybody after approval.
class AddNewsScreen extends StatefulWidget {
  final Map<String, dynamic>? existing;

  const AddNewsScreen({super.key, this.existing});

  @override
  State<AddNewsScreen> createState() => _AddNewsScreenState();
}

class _AddNewsScreenState extends State<AddNewsScreen> {
  final TextEditingController _ta = TextEditingController();
  final TextEditingController _en = TextEditingController();
  final TextEditingController _link = TextEditingController();
  String _image = '';
  XFile? _picked;
  bool _saving = false;

  int? get _id => widget.existing == null ? null : (widget.existing!['newsId'] as num?)?.toInt();

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _ta.text = (e['titleTa'] ?? '').toString();
      _en.text = (e['titleEn'] ?? '').toString();
      _link.text = (e['linkUrl'] ?? '').toString();
      _image = (e['imageFile'] ?? '').toString();
    }
  }

  @override
  void dispose() {
    _ta.dispose();
    _en.dispose();
    _link.dispose();
    super.dispose();
  }

  void _msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _pick() async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1000, maxHeight: 1000, imageQuality: 78);
      if (x != null) setState(() => _picked = x);
    } catch (_) {
      _msg(app.tr('Could not open the gallery.', 'கேலரியைத் திறக்க முடியவில்லை.'));
    }
  }

  Future<void> _save() async {
    if (_ta.text.trim().isEmpty && _en.text.trim().isEmpty) {
      _msg(app.tr('Please write the news title in Tamil or English.', 'செய்தித் தலைப்பை தமிழில் அல்லது ஆங்கிலத்தில் எழுதுங்கள்.'));
      return;
    }
    setState(() => _saving = true);
    try {
      var image = _image;
      if (_picked != null) {
        final bytes = await _picked!.readAsBytes();
        final r = await BusApi.postBytes('/news/image', bytes) as Map<String, dynamic>;
        image = (r['file'] ?? '').toString();
      }
      final body = {'titleTa': _ta.text.trim(), 'titleEn': _en.text.trim(), 'linkUrl': _link.text.trim(), 'imageFile': image};
      await BusApi.post(_id == null ? '/news/mine' : '/news/mine/$_id', body);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.check_circle_rounded, color: Color(0xFF2E7D32), size: 36),
          title: Text(app.tr('News saved', 'செய்தி சேமிக்கப்பட்டது')),
          content: Text(app.tr('Thank you! Your news will appear for everyone after it is approved.',
              'நன்றி! ஒப்புதல் கிடைத்த பிறகு உங்கள் செய்தி அனைவருக்கும் தெரியும்.')),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(app.tr('OK', 'சரி')))],
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _msg(e.toString());
      }
    }
  }

  Widget _photo() {
    Widget? preview;
    if (_picked != null) {
      preview = FutureBuilder(
        future: _picked!.readAsBytes(),
        builder: (c, snap) => snap.hasData
            ? Image.memory(snap.data!, fit: BoxFit.cover, width: double.infinity, height: double.infinity)
            : const Center(child: CircularProgressIndicator()),
      );
    } else if (_image.isNotEmpty && repo.mediaUrl(_image) != null) {
      preview = CachedNetworkImage(imageUrl: repo.mediaUrl(_image)!, fit: BoxFit.cover, width: double.infinity, height: double.infinity);
    }
    return InkWell(
      onTap: _saving ? null : _pick,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        height: preview != null ? 190 : null,
        width: double.infinity,
        padding: preview != null ? null : const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: kNxBorder, width: 1.5)),
        clipBehavior: Clip.antiAlias,
        child: preview ??
            Row(
              children: [
                const Icon(Icons.add_photo_alternate_outlined, size: 38, color: kNxNavy),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(app.tr('Add a photo (optional)', 'புகைப்படம் சேர்க்க (விருப்பம்)'), style: ts(16.5, weight: FontWeight.w700, color: kNxInk)),
                      const SizedBox(height: 2),
                      Text(app.tr('Choose from your phone', 'சாதனத்திலிருந்து தேர்வு செய்யுங்கள்'), style: ts(14, color: kNxMuted)),
                    ],
                  ),
                ),
                const Icon(Icons.add_rounded, size: 30, color: kNxGold),
              ],
            ),
      ),
    );
  }

  InputDecoration _dec({String? hint, IconData? icon}) => InputDecoration(
        hintText: hint,
        hintStyle: ts(15, color: kNxMuted),
        prefixIcon: icon == null ? null : Icon(icon, color: kNxNavy),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: kNxBorder, width: 1.4)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: kNxNavy, width: 1.6)),
      );

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 14, 0, 8),
        child: Text(t, style: ts(16, weight: FontWeight.w700, color: kNxInk)),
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
                  title: editing ? app.tr('Change news', 'செய்தியை மாற்று') : app.tr('Add news', 'செய்தி சேர்க்க'),
                  subtitle: app.tr('Share useful information with our town.', 'நம் ஊருக்குப் பயனுள்ள தகவலைப் பகிருங்கள்.'),
                  place: app.tr('Aruppukottai', 'அருப்புக்கோட்டை'),
                  asset: 'news',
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
                          app.tr('Your news is saved first. It is shown to everyone only after approval.', 'உங்கள் செய்தி முதலில் சேமிக்கப்படும். ஒப்புதலுக்குப் பிறகே அனைவருக்கும் தெரியும்.'),
                          style: ts(15, color: const Color(0xFF6B4F1D), height: 1.4),
                        ),
                      ),
                      const SizedBox(height: 14),
                      _photo(),
                      NxSectionHead(app.tr('News headline', 'செய்தித் தலைப்பு')),
                      _label(app.tr('Title in Tamil', 'தமிழில் தலைப்பு')),
                      TextField(controller: _ta, maxLines: 3, minLines: 3, maxLength: 400, style: ts(16, color: kNxInk), decoration: _dec()),
                      _label(app.tr('Title in English', 'ஆங்கிலத்தில் தலைப்பு')),
                      TextField(controller: _en, maxLines: 3, minLines: 3, maxLength: 300, style: ts(16, color: kNxInk), decoration: _dec()),
                      _label(app.tr('Link (optional)', 'இணைப்பு (விருப்பம்)')),
                      TextField(controller: _link, keyboardType: TextInputType.url, style: ts(16, color: kNxInk), decoration: _dec(hint: 'https://...', icon: Icons.link_rounded)),
                      const SizedBox(height: 22),
                      Material(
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
                            onTap: _saving ? null : _save,
                            child: Center(
                              child: _saving
                                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.6, color: Colors.white))
                                  : Text(app.tr('Save', 'சேமி'), style: ts(19, weight: FontWeight.w800, color: Colors.white)),
                            ),
                          ),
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
  }
}

/// The news I sent, with the approval status of each.
class MyNewsScreen extends StatefulWidget {
  const MyNewsScreen({super.key});

  @override
  State<MyNewsScreen> createState() => _MyNewsScreenState();
}

class _MyNewsScreenState extends State<MyNewsScreen> {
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
      final d = await BusApi.get('/news/mine');
      final list = <Map<String, dynamic>>[];
      if (d is List) {
        for (final e in d) {
          if (e is Map) list.add(Map<String, dynamic>.from(e));
        }
      }
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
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
      child: Text(text, style: ts(11.5, weight: FontWeight.w800, color: fg)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kNxBg,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: kNxNavy,
        foregroundColor: Colors.white,
        onPressed: () async {
          await openAddNews(context);
          if (mounted) _load();
        },
        icon: const Icon(Icons.add_rounded),
        label: Text(app.tr('Add news', 'செய்தி சேர்க்க'), style: ts(16, weight: FontWeight.w800, color: Colors.white)),
      ),
      body: Column(
        children: [
          const NxTopBar(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(app.tr('My news', 'நான் அனுப்பிய செய்திகள்'), style: ts(25, weight: FontWeight.w800, color: kNxInk, height: 1.2)),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: _loading
                  ? ListView(children: const [SizedBox(height: 140), Center(child: CircularProgressIndicator())])
                  : _error != null
                      ? ListView(children: [const SizedBox(height: 120), Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(_error!, textAlign: TextAlign.center, style: ts(15, color: kNxMuted))))])
                      : _items.isEmpty
                          ? ListView(children: [
                              const SizedBox(height: 100),
                              Center(child: Text(app.tr('You have not sent any news yet.', 'நீங்கள் இன்னும் செய்தி எதுவும் அனுப்பவில்லை.'), style: ts(16, color: kNxMuted))),
                            ])
                          : ListView(
                              padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
                              children: [
                                for (final n in _items)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Container(
                                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: kNxBorder, width: 1.4)),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(22),
                                        onTap: () async {
                                          await openAddNews(context, existing: n);
                                          if (mounted) _load();
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.all(16),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                app.lang == 'ta'
                                                    ? ((n['titleTa'] ?? '').toString().isNotEmpty ? n['titleTa'].toString() : (n['titleEn'] ?? '').toString())
                                                    : ((n['titleEn'] ?? '').toString().isNotEmpty ? n['titleEn'].toString() : (n['titleTa'] ?? '').toString()),
                                                maxLines: 3,
                                                overflow: TextOverflow.ellipsis,
                                                style: ts(16, weight: FontWeight.w700, color: kNxInk, height: 1.3),
                                              ),
                                              const SizedBox(height: 10),
                                              Row(
                                                children: [
                                                  _chip((n['status'] ?? 'Pending').toString()),
                                                  const Spacer(),
                                                  const Icon(Icons.edit_outlined, size: 20, color: kNxNavy),
                                                ],
                                              ),
                                              if ((n['status'] ?? '') == 'Rejected' && (n['reviewNote'] ?? '').toString().isNotEmpty)
                                                Padding(
                                                  padding: const EdgeInsets.only(top: 8),
                                                  child: Text(n['reviewNote'].toString(), style: ts(13.5, color: kNxMuted)),
                                                ),
                                            ],
                                          ),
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
