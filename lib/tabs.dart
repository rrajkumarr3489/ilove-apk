import 'package:flutter/material.dart';

import 'app_state.dart';
import 'auth/auth_guard.dart';
import 'auth/auth_service.dart';
import 'bus/bus_api.dart';
import 'bus/bus_models.dart';
import 'bus/bus_repo.dart';
import 'bus/bus_results_screen.dart';
import 'bus/bus_submit_screens.dart';
import 'bus/bus_widgets.dart';
import 'bus/notices_screen.dart';
import 'bus/route_detail_screen.dart';
import 'config.dart';
import 'report_issue.dart';
import 'screen_header.dart';
import 'theme.dart';
import 'theme_color.dart';
import 'widgets.dart';
import 'wallet/wallet_screen.dart';
import 'wallet/wallet_store.dart';
import 'new_header.dart';
import 'feature_flags.dart';

Widget _pageTitle(String text, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Row(
        children: [
          Expanded(child: Text(text, style: ts(24, weight: FontWeight.w900))),
          if (trailing != null) trailing,
        ],
      ),
    );

// ---------------------------------------------------------------- favorites

class FavoritesTab extends StatelessWidget {
  const FavoritesTab({super.key});

  Widget _card(List<Widget> rows) => Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: kNxBorder, width: 1.4)),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Column(children: rows),
      );

  Widget _item({required IconData icon, required String title, String? sub, required VoidCallback onTap, VoidCallback? onUnsave, bool last = false}) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: Color(0xFFE6EDF6)))),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: kNxSoft, borderRadius: BorderRadius.circular(16)),
              child: Icon(icon, color: kNxNavy, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(16, weight: FontWeight.w800, color: kNxInk)),
                  if (sub != null && sub.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13, color: kNxMuted)),
                  ],
                ],
              ),
            ),
            if (onUnsave != null)
              GestureDetector(
                onTap: onUnsave,
                behavior: HitTestBehavior.opaque,
                child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.favorite_rounded, color: Color(0xFFD64560), size: 24)),
              )
            else
              const Icon(Icons.chevron_right_rounded, color: kNxGold, size: 28),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([repo, app]),
      builder: (context, _) {
        final routes = [for (final id in repo.favRoutes) if (repo.routes[id] != null) repo.routes[id]!];
        final searches = repo.favSearches;
        final trips = [for (final id in repo.favTrips) if (repo.tripById(id) != null && repo.routes[repo.tripById(id)!.routeId] != null) repo.tripById(id)!];
        final empty = routes.isEmpty && searches.isEmpty && trips.isEmpty;
        return Container(
          color: kNxBg,
          child: Column(
            children: [
              const NxTopBar(showBack: false),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 28),
                  children: [
                    NxHero(
                      eyebrow: app.tr('YOUR COLLECTION', 'உங்கள் சேமிப்பு'),
                      title: app.tr('Favorites', 'பிடித்தவை'),
                      subtitle: app.tr('Your saved buses, trains and searches', 'நீங்கள் சேமித்த பேருந்துகள், தேடல்கள்'),
                      place: app.tr('Aruppukottai', 'அருப்புக்கோட்டை'),
                      icon: Icons.favorite_rounded,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (empty)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(10, 40, 10, 10),
                              child: Column(
                                children: [
                                  Container(
                                    width: 74,
                                    height: 74,
                                    decoration: BoxDecoration(color: kNxSoft, shape: BoxShape.circle, border: Border.all(color: kNxBorder)),
                                    child: const Icon(Icons.favorite_border_rounded, color: kNxNavy, size: 34),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(app.tr('Nothing saved yet', 'இன்னும் எதுவும் சேமிக்கவில்லை'), textAlign: TextAlign.center, style: ts(18, weight: FontWeight.w800, color: kNxInk)),
                                  const SizedBox(height: 6),
                                  Text(
                                    app.tr('Tap the heart on a bus or a search to keep it here.', 'பேருந்து அல்லது தேடலில் இதய குறியைத் தட்டினால் இங்கே இருக்கும்.'),
                                    textAlign: TextAlign.center,
                                    style: ts(14, color: kNxMuted, height: 1.4),
                                  ),
                                ],
                              ),
                            ),
                          if (trips.isNotEmpty) ...[
                            NxSectionHead(app.tr('Saved timings', 'சேமித்த நேரங்கள்')),
                            _card([
                              for (var i = 0; i < trips.length; i++)
                                _item(
                                  icon: Icons.access_time_filled_rounded,
                                  title: routeTitle(repo.routes[trips[i].routeId]!),
                                  sub: app.tr('Departs ', 'புறப்பாடு ') + fmtClock(trips[i].departMin),
                                  last: i == trips.length - 1,
                                  onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => RouteDetailScreen(routeId: trips[i].routeId, date: DateTime.now()))),
                                  onUnsave: () => repo.toggleFavTrip(trips[i].id),
                                ),
                            ]),
                          ],
                          if (searches.isNotEmpty) ...[
                            NxSectionHead(app.tr('Saved searches', 'சேமித்த தேடல்கள்')),
                            _card([
                              for (var i = 0; i < searches.length; i++)
                                _item(
                                  icon: Icons.history_rounded,
                                  title: '${repo.placeName(searches[i].fromId)} → ${repo.placeName(searches[i].toId)}',
                                  last: i == searches.length - 1,
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) => BusResultsScreen(fromId: searches[i].fromId, toId: searches[i].toId, viaId: searches[i].viaId, date: DateTime.now()),
                                    ),
                                  ),
                                  onUnsave: () => repo.toggleFavSearch(searches[i]),
                                ),
                            ]),
                          ],
                          if (routes.isNotEmpty) ...[
                            NxSectionHead(app.tr('Saved buses', 'சேமித்த பேருந்துகள்')),
                            _card([
                              for (var i = 0; i < routes.length; i++)
                                _item(
                                  icon: Icons.directions_bus_rounded,
                                  title: routeTitle(routes[i]),
                                  sub: '${typeName(routes[i].typeId)} ${routes[i].routeNo}'.trim(),
                                  last: i == routes.length - 1,
                                  onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => RouteDetailScreen(routeId: routes[i].id, date: DateTime.now()))),
                                  onUnsave: () => repo.toggleFavRoute(routes[i].id),
                                ),
                            ]),
                          ],
                          const SizedBox(height: 14),
                          Text(app.tr('Stored on this device.', 'இந்த போனில் சேமிக்கப்பட்டுள்ளது.'), style: ts(12.5, color: kNxMuted)),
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

// ---------------------------------------------------------------- updates

class UpdatesTab extends StatelessWidget {
  const UpdatesTab({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _pageTitle(
              app.tr('Bus timing updates', 'பேருந்து நேர மாற்றங்கள்'),
              trailing: IconButton(
                tooltip: app.tr('Refresh', 'புதுப்பி'),
                icon: repo.syncing
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2))
                    : const Icon(Icons.refresh_rounded),
                onPressed: repo.syncing ? null : () => repo.sync(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Text(
                app.tr('Bus timings updated: ${agoText(repo.lastSync)}', 'பேருந்து நேரங்கள் புதுப்பிக்கப்பட்டது: ${agoText(repo.lastSync)}'),
                style: ts(12.5, color: kMuted),
              ),
            ),
            const Expanded(child: NoticeList()),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------- settings

class SettingsTab extends StatefulWidget {
  const SettingsTab({super.key});

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  @override
  void initState() {
    super.initState();
    themeColor.addListener(_onTheme);
  }

  @override
  void dispose() {
    themeColor.removeListener(_onTheme);
    super.dispose();
  }

  void _onTheme() {
    if (mounted) setState(() {});
  }

  Widget _row(IconData icon, String title, {String? sub, VoidCallback? onTap, Color? color, Widget? trailing, bool last = false}) {
    final c = color ?? kNxInk;
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: color == null ? kNxSoft : const Color(0xFFFCE9EA), borderRadius: BorderRadius.circular(15)),
              child: Icon(icon, color: color ?? kNxNavy, size: 23),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(16, weight: FontWeight.w800, color: c)),
                  if (sub != null) ...[
                    const SizedBox(height: 2),
                    Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(13, color: kNxMuted)),
                  ],
                ],
              ),
            ),
            trailing ?? (onTap == null ? const SizedBox() : const Icon(Icons.chevron_right_rounded, color: kNxGold, size: 28)),
          ],
        ),
      ),
    );
  }

  /// White rounded card of rows. The last row loses its line.
  Widget _group(List<Widget> children) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: kNxBorder, width: 1.4)),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const Divider(height: 1, thickness: 1, color: Color(0xFFE6EDF6)),
              children[i],
            ],
          ]),
        ),
      );

  Future<void> _serverDialog() async {
    final r = await showFieldsDialog(
      context,
      title: app.tr('Server address', 'சர்வர் முகவரி'),
      note: app.tr('Example: https://api.yoursite.com', 'எ.கா: https://api.yoursite.com'),
      fields: [FieldSpec(app.tr('Address', 'முகவரி'), initial: app.serverText, keyboard: TextInputType.url)],
      okLabel: app.tr('Save', 'சேமி'),
    );
    if (r == null) return;
    await app.setServer(r[0]);
    repo.sync(full: true);
  }

  Future<void> _editProfile() async {
    final r = await showFieldsDialog(
      context,
      title: app.tr('Edit profile', 'சுயவிவரத்தை மாற்று'),
      fields: [
        FieldSpec(app.tr('Name', 'பெயர்'), initial: auth.name),
        FieldSpec(app.tr('E-mail (optional)', 'மின்னஞ்சல் (விருப்பம்)'), initial: auth.email, keyboard: TextInputType.emailAddress),
      ],
      okLabel: app.tr('Save', 'சேமி'),
    );
    if (r == null) return;
    if (r[0].length < 2) {
      if (mounted) showMsg(context, app.tr('Enter your name.', 'உங்கள் பெயரை உள்ளிடவும்.'));
      return;
    }
    try {
      await auth.updateProfile(r[0], r[1]);
      if (mounted) showMsg(context, app.tr('Saved.', 'சேமிக்கப்பட்டது.'));
    } catch (e) {
      if (mounted) showMsg(context, BusApi.friendly(e));
    }
  }

  Future<void> _changePassword() async {
    final r = await showFieldsDialog(
      context,
      title: app.tr('Change password', 'கடவுச்சொல்லை மாற்று'),
      fields: [
        FieldSpec(app.tr('Current password', 'தற்போதைய கடவுச்சொல்'), obscure: true),
        FieldSpec(app.tr('New password (6+ characters)', 'புதிய கடவுச்சொல் (6+ எழுத்துகள்)'), obscure: true),
      ],
      okLabel: app.tr('Change', 'மாற்று'),
    );
    if (r == null) return;
    if (r[1].length < 6) {
      if (mounted) showMsg(context, app.tr('New password must be at least 6 characters.', 'புதிய கடவுச்சொல் குறைந்தது 6 எழுத்துகள் இருக்க வேண்டும்.'));
      return;
    }
    try {
      await auth.changePassword(r[0], r[1]);
      if (mounted) showMsg(context, app.tr('Password changed.', 'கடவுச்சொல் மாற்றப்பட்டது.'));
    } catch (e) {
      if (mounted) showMsg(context, BusApi.friendly(e));
    }
  }

  Future<void> _logout() async {
    final ok = await confirmDialog(context, app.tr('Logout?', 'வெளியேறவா?'),
        app.tr('You can still view bus timings as a guest.', 'விருந்தினராக பேருந்து நேரங்களைத் தொடர்ந்து பார்க்கலாம்.'),
        okLabel: app.tr('Logout', 'வெளியேறு'));
    if (ok) {
      wallet.clear();
      await auth.logout();
    }
  }

  Future<void> _deleteAccount() async {
    final r = await showFieldsDialog(
      context,
      title: app.tr('Delete my account', 'என் கணக்கை நீக்கு'),
      note: app.tr('This cannot be undone. Enter your password to confirm.',
          'இதை மீட்க முடியாது. உறுதிசெய்ய கடவுச்சொல்லை உள்ளிடவும்.'),
      fields: [FieldSpec(app.tr('Password', 'கடவுச்சொல்'), obscure: true)],
      okLabel: app.tr('Delete', 'நீக்கு'),
    );
    if (r == null) return;
    try {
      await auth.deleteAccount(r[0]);
      wallet.clear();
      if (mounted) showMsg(context, app.tr('Your account was deleted.', 'உங்கள் கணக்கு நீக்கப்பட்டது.'));
    } catch (e) {
      if (mounted) showMsg(context, BusApi.friendly(e));
    }
  }

  Future<void> _redownload() async {
    final ok = await confirmDialog(
        context,
        app.tr('Download again?', 'மீண்டும் பதிவிறக்கவா?'),
        app.tr('The bus timetable is fetched fresh from the server and replaces the copy saved on this phone.',
            'பேருந்து நேரங்கள் சர்வரிலிருந்து புதிதாக எடுக்கப்பட்டு, இந்த போனில் சேமித்த நகலை மாற்றும்.'));
    if (!ok) return;
    final done = await repo.sync(full: true);
    if (mounted) showMsg(context, done ? app.tr('Timetable updated.', 'நேரங்கள் புதுப்பிக்கப்பட்டன.') : (repo.lastError ?? ''));
  }

  Widget _account() {
    final box = BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26), border: Border.all(color: kNxBorder, width: 1.4));
    if (!auth.loggedIn) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: box,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: const BoxDecoration(color: kNxSoft, shape: BoxShape.circle),
                  child: const Icon(Icons.person_outline_rounded, color: kNxNavy, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(app.tr('Guest', 'விருந்தினர்'), style: ts(20, weight: FontWeight.w800, color: kNxInk)),
                      const SizedBox(height: 2),
                      Text(app.tr('You can view all bus timings.', 'அனைத்து பேருந்து நேரங்களையும் பார்க்கலாம்.'), style: ts(13.5, color: kNxMuted, height: 1.3)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              app.tr('Register to add new buses and timings.', 'புதிய பேருந்து, நேரங்களைச் சேர்க்க பதிவு செய்யுங்கள்.'),
              style: ts(13.5, color: kNxMuted, height: 1.4),
            ),
            const SizedBox(height: 14),
            NxButton(
              app.tr('Register / Login', 'பதிவு / உள்நுழை'),
              onTap: () => requireLogin(context,
                  whyEn: 'Register (or login) to add new buses and timings, and to follow your entries.',
                  whyTa: 'புதிய பேருந்து, நேரங்களைச் சேர்க்கவும், உங்கள் பதிவுகளைப் பார்க்கவும் பதிவு செய்யுங்கள் அல்லது உள்நுழையுங்கள்.'),
            ),
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: box,
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFF2B7BAE), Color(0xFF1B4F80)])),
            child: Text(auth.name.isEmpty ? '?' : auth.name.characters.first.toUpperCase(), style: ts(23, weight: FontWeight.w800, color: Colors.white)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(auth.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(20, weight: FontWeight.w800, color: kNxInk)),
                const SizedBox(height: 2),
                Text('+91 ${auth.mobile}', style: ts(14, color: kNxMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([app, auth, repo]),
      builder: (context, _) {
        final disc = app.tr(repo.settings['Bus.DisclaimerEn'] ?? '', repo.settings['Bus.DisclaimerTa'] ?? '');
        return Container(
          color: kNxBg,
          child: Column(
            children: [
              const NxTopBar(showBack: false),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 28),
                  children: [
                    NxHero(
                      eyebrow: app.tr('YOUR SPACE', 'உங்கள் இடம்'),
                      title: app.tr('Settings', 'அமைப்புகள்'),
                      subtitle: app.tr('Language, account and about', 'மொழி, கணக்கு, தகவல்கள்'),
                      place: app.tr('Aruppukottai', 'அருப்புக்கோட்டை'),
                      icon: Icons.person_outline_rounded,
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
            _account(),
            const SizedBox(height: 14),
            if (auth.loggedIn && showWallet) ...[
              const WalletMeCard(),
              const SizedBox(height: 14),
            ],
            if (auth.loggedIn)
              _group([
                _row(Icons.add_road, app.tr('Add a new bus', 'புதிய பேருந்தைச் சேர்'), onTap: () => openAddBus(context)),
                _row(Icons.history_edu_outlined, app.tr('My entries', 'என் பதிவுகள்'), onTap: () => openMyEntries(context)),
                _row(Icons.edit_outlined, app.tr('Edit profile', 'சுயவிவரத்தை மாற்று'), onTap: _editProfile),
                _row(Icons.lock_reset, app.tr('Change password', 'கடவுச்சொல்லை மாற்று'), onTap: _changePassword),
              ])
            else
              _group([
                _row(Icons.add_road, app.tr('Add a new bus', 'புதிய பேருந்தைச் சேர்'),
                    sub: app.tr('Registration needed', 'பதிவு தேவை'), onTap: () => openAddBus(context)),
              ]),
            _group([
              _row(Icons.translate_rounded, app.tr('Language', 'மொழி'), trailing: const NxLangPill()),
              const ThemeColorRow(),
              _row(Icons.sync, app.tr('Bus timetable', 'பேருந்து நேரங்கள்'),
                  sub: repo.syncing
                      ? app.tr('Updating...', 'புதுப்பிக்கிறது...')
                      : app.tr('Updated ${agoText(repo.lastSync)}', 'புதுப்பிக்கப்பட்டது: ${agoText(repo.lastSync)}'),
                  onTap: repo.syncing ? null : () => repo.sync(),
                  trailing: repo.syncing
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2))
                      : const Icon(Icons.refresh_rounded, color: kMuted)),
              _row(Icons.cloud_download_outlined, app.tr('Download timetable again', 'நேரங்களை மீண்டும் பதிவிறக்கு'),
                  onTap: repo.syncing ? null : _redownload),
            ]),
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(
                app.tr(
                    'Timings always come from our server. This phone only keeps the last copy it downloaded, so you can still see timings when there is no internet.',
                    'நேரங்கள் எப்போதும் எங்கள் சர்வரிலிருந்தே வருகின்றன. இணையம் இல்லாதபோதும் பார்க்க, கடைசியாக பதிவிறக்கிய நகலை மட்டும் இந்த போன் வைத்திருக்கும்.'),
                style: ts(12.5, color: kNxMuted, height: 1.4),
              ),
            ),
            _group([
              _row(Icons.campaign_outlined, app.tr('Notices', 'அறிவிப்புகள்'),
                  onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const NoticesScreen()))),
              _row(Icons.flag_outlined, app.tr('Report an issue', 'சிக்கலைத் தெரிவி'), onTap: () => openReportIssue(context)),
              _row(Icons.history_rounded, app.tr('My reports', 'என் புகார்கள்'), onTap: () => openMyReports(context)),
              _row(Icons.info_rounded, app.tr('About', 'பற்றி'),
                  sub: 'I Love Aruppukottai  v$kAppVersion',
                  onTap: () => showDialog<void>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('I Love Aruppukottai'),
                          content: Text(
                            disc.isEmpty ? app.tr('Our town, our people, our app.', 'நம் ஊர், நம் மக்கள், நம் ஆப்.') : disc,
                            style: ts(14, height: 1.4),
                          ),
                          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(app.tr('OK', 'சரி')))],
                        ),
                      )),
            ]),
            if (auth.loggedIn)
              _group([
                _row(Icons.logout, app.tr('Logout', 'வெளியேறு'), onTap: _logout),
                _row(Icons.delete_outline, app.tr('Delete my account', 'என் கணக்கை நீக்கு'), color: kRed, onTap: _deleteAccount),
              ]),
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
