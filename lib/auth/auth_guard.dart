import 'package:flutter/material.dart';

import '../app_state.dart';
import '../new_header.dart';
import '../theme.dart';
import 'auth_screen.dart';
import 'auth_service.dart';

/// Guests may look at everything, but may not add or change anything.
/// Call this before any action that saves data: it returns true when somebody is
/// logged in. If not, it explains why, offers Login / Register / Cancel, opens the
/// register (or login) screen on top of the current screen, and returns true only
/// after a successful sign-in - so the caller carries on exactly where it was.
Future<bool> requireLogin(BuildContext context, {String? whyEn, String? whyTa}) async {
  if (auth.loggedIn) return true;

  final choice = await showDialog<String>(
    context: context,
    barrierColor: const Color(0x8017375E),
    builder: (ctx) => Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30), side: const BorderSide(color: kNxBorder, width: 1.4)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(color: kNxSoft, shape: BoxShape.circle),
                child: const Icon(Icons.lock_person_outlined, color: kNxNavy, size: 36),
              ),
            ),
            const SizedBox(height: 16),
            Text(app.tr('Please register first', 'முதலில் பதிவு செய்யுங்கள்'), textAlign: TextAlign.center, style: ts(21, weight: FontWeight.w800, color: kNxInk)),
            const SizedBox(height: 10),
            Text(
              app.tr(
                whyEn ??
                    'To add a new bus or timing you must be registered, so we know who added it. '
                        'You can still view all bus timings as a guest.',
                whyTa ??
                    'புதிய பேருந்து அல்லது நேரத்தைச் சேர்க்க நீங்கள் பதிவு செய்திருக்க வேண்டும் - யார் சேர்த்தார்கள் என்பது தெரிய வேண்டும். '
                        'விருந்தினராக அனைத்து பேருந்து நேரங்களையும் பார்க்கலாம்.',
              ),
              textAlign: TextAlign.center,
              style: ts(15, color: kNxMuted, height: 1.45),
            ),
            const SizedBox(height: 22),
            Material(
              color: Colors.transparent,
              child: Ink(
                height: 56,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(colors: [Color(0xFF2B7BAE), Color(0xFF1B4F80)]),
                  boxShadow: const [BoxShadow(color: Color(0x401D5282), blurRadius: 10, offset: Offset(0, 4))],
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => Navigator.pop(ctx, 'register'),
                  child: Center(child: Text(app.tr('Register', 'பதிவு செய்'), style: ts(17, weight: FontWeight.w800, color: Colors.white))),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Material(
              color: Colors.transparent,
              child: Ink(
                height: 54,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), color: Colors.white, border: Border.all(color: kNxBorder, width: 1.5)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => Navigator.pop(ctx, 'login'),
                  child: Center(child: Text(app.tr('Login', 'உள்நுழை'), style: ts(17, weight: FontWeight.w800, color: kNxNavy))),
                ),
              ),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'cancel'),
              child: Text(app.tr('Cancel', 'ரத்து'), style: ts(15.5, weight: FontWeight.w700, color: kNxMuted)),
            ),
          ],
        ),
      ),
    ),
  );

  if (choice != 'login' && choice != 'register') return false; // cancelled: nothing is allowed
  if (!context.mounted) return false;
  final ok = await Navigator.push<bool>(
    context,
    MaterialPageRoute<bool>(
      fullscreenDialog: true,
      builder: (_) => AuthScreen(startRegister: choice == 'register'),
    ),
  );
  return ok == true && auth.loggedIn;
}
