import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'screens/auth_screen.dart';
import 'screens/events_screen.dart';
import 'screens/splash_screen.dart';
import 'state/app_store.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(AppTheme.darkStatusIcons);
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // Allows running on platforms/tests without native Firebase config.
  }
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppStore()..init(),
      child: const NimantranApp(),
    ),
  );
}

class NimantranApp extends StatefulWidget {
  const NimantranApp({super.key});

  @override
  State<NimantranApp> createState() => _NimantranAppState();
}

class _NimantranAppState extends State<NimantranApp> {
  bool _minSplashDone = false;
  bool _maxSplashDone = false;
  Timer? _minTimer;
  Timer? _maxTimer;

  @override
  void initState() {
    super.initState();
    // Minimum splash time so the logo animation feels intentional and smooth.
    _minTimer = Timer(const Duration(milliseconds: 1000), () {
      if (mounted) setState(() => _minSplashDone = true);
    });
    // Safety timeout so offline users are never stuck on the splash screen.
    _maxTimer = Timer(const Duration(milliseconds: 3500), () {
      if (mounted) setState(() => _maxSplashDone = true);
    });
  }

  @override
  void dispose() {
    _minTimer?.cancel();
    _maxTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();

    final bool dataReady = store.initialized &&
        (store.currentUser == null || store.eventsLoaded);
    final bool showSplash = !_maxSplashDone && (!_minSplashDone || !dataReady);

    final Widget screen;
    if (showSplash) {
      screen = SplashScreen(
        key: const ValueKey('splash'),
        statusText: !store.initialized
            ? 'Starting Nimantran...'
            : store.currentUser != null && !store.eventsLoaded
                ? 'Loading your prasangs...'
                : null,
      );
    } else if (store.currentUser == null) {
      screen = const AuthScreen(key: ValueKey('auth'));
    } else {
      screen = const EventsScreen(key: ValueKey('events'));
    }

    return MaterialApp(
      title: 'Nimantran',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: mq.textScaler.clamp(
              minScaleFactor: 0.9,
              maxScaleFactor: 1.05,
            ),
          ),
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
            child: child,
          ),
        );
      },
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 420),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeIn,
        child: screen,
      ),
    );
  }
}
