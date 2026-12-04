import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'screens/welcome_screen.dart';
import 'data/event_ledger.dart';
import 'services/auth_service.dart';
import 'services/firebase_auth_service.dart';
import 'services/passenger_button_service.dart';
import 'services/real_ble_button_service.dart';
import 'state/app_state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Accounts need Firebase. If it cannot start, the app still opens and the
  // login screen says accounts are unavailable.
  AuthService? auth;
  try {
    await Firebase.initializeApp();
    auth = FirebaseAuthService();
  } on Object catch (error) {
    debugPrint('Firebase could not start: $error');
  }
  runApp(PassaGoApp(auth: auth));
}

class PassaGoApp extends StatefulWidget {
  const PassaGoApp({
    super.key,
    this.buttonService,
    this.auth,
  });

  final PassengerButtonService? buttonService;
  final AuthService? auth;

  @override
  State<PassaGoApp> createState() => _PassaGoAppState();
}

class _PassaGoAppState extends State<PassaGoApp> {
  late final PassengerButtonService _button =
      widget.buttonService ?? RealBleButtonService();
  late final AppState _state = AppState(
    _button,
    ledger: SqliteEventLedger(),
    auth: widget.auth,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_state.restoreSession());
  }

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: _state,
      child: AnimatedBuilder(
        animation: _state,
        builder: (context, _) => MaterialApp(
          title: 'PassaGo',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: _state.themeMode,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(_state.largeText ? 1.2 : 1.0),
            ),
            child: child ?? const SizedBox.shrink(),
          ),
          home: const WelcomeScreen(),
        ),
      ),
    );
  }
}
