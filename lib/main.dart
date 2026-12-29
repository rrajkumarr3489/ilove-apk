import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_state.dart';
import 'auth/auth_service.dart';
import 'bus/bus_repo.dart';
import 'home_shell.dart';
import 'push_service.dart';
import 'splash_screen.dart';
import 'theme.dart';
import 'theme_color.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Portrait only: the app never turns sideways.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await app.init();
  await themeColor.init();
  await repo.init();
  runApp(const ILoveApkApp());
}

class ILoveApkApp extends StatelessWidget {
  const ILoveApkApp({super.key});

  @override
  Widget build(BuildContext context) {
    // The accent colour the person chose in Settings (see theme_color.dart).
    return ListenableBuilder(
      listenable: themeColor,
      builder: (context, _) => MaterialApp(
      title: 'I Love APK',
      debugShowCheckedModeBanner: false,
      navigatorKey: rootNavigatorKey,
      theme: buildTheme(themeColor.palette.brand),
      // The text size the person chose in Settings applies to every screen of the app.
      builder: (context, child) => ListenableBuilder(
        listenable: app,
        builder: (context, _) {
          // The phone's own font size counts only up to 1.1, so a "large font" phone setting cannot break the layouts.
          final sys = MediaQuery.textScalerOf(context).scale(1.0);
          final base = sys > 1.1 ? 1.1 : sys;
          // One place to tune how big all text is. Tamil letters look bigger than English ones, so they are made a little smaller.
          const double kTamilFit = 0.88;
          const double kEnglishFit = 0.93;
          final fit = app.lang == 'ta' ? kTamilFit : kEnglishFit;
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(base * fit * app.textScale)),
            child: child ?? const SizedBox.shrink(),
          );
        },
      ),
      home: const AppGate(),
      ),
    );
  }
}

/// The home screen opens straight away - nobody has to register just to look at bus timings.
/// Registration is asked for only when someone wants to add or change something
/// (see requireLogin in auth/auth_guard.dart).
class AppGate extends StatefulWidget {
  const AppGate({super.key});

  @override
  State<AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<AppGate> {
  bool _showSplash = true;
  Timer? _splashTimer;

  @override
  void dispose() {
    _splashTimer?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // The "I Love APK" opening animation stays for 3 seconds (the data loads behind it), then the home screen opens.
    _splashTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _showSplash = false);
    });
    // Quietly confirm a saved login (if any) and refresh the bus timetable in the background.
    auth.validate();
    repo.registerDevice();
    repo.loadConfig();
    repo.autoSync();
    PushService.init();   // does nothing until lib/firebase_config.dart is filled
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 450),
        child: _showSplash ? const SplashScreen(key: ValueKey('splash')) : const HomeShell(key: ValueKey('home')),
      );
}
