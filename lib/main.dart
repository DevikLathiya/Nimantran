import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/auth_screen.dart';
import 'screens/events_screen.dart';
import 'state/app_store.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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

class NimantranApp extends StatelessWidget {
  const NimantranApp({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();

    return MaterialApp(
      title: 'Nimantran',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: !store.initialized
          ? const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            )
          : store.currentUser == null
              ? const AuthScreen()
              : const EventsScreen(),
    );
  }
}
