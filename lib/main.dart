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
          final base = MediaQuery.textScalerOf(context).scale(1.0);
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(base * app.textScale)),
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
