import 'dart:async';

import 'package:flutter/material.dart';

import 'data/demo_data_store.dart';
import 'data/event_ledger.dart';
import 'services/demo_auth_service.dart';
import 'services/passenger_button_service.dart';
import 'services/real_ble_button_service.dart';
import 'services/firebase_backend.dart';
import 'screens/shift_gate.dart';
import 'screens/welcome_screen.dart';
import 'state/app_state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final firebase = FirebaseBackend();
  await firebase.initialize();
  runApp(PassaGoApp(firebaseBackend: firebase));
}

class PassaGoApp extends StatefulWidget {
  const PassaGoApp({
    super.key,
    this.buttonService,
    this.demoAuthService,
    this.demoDataStore,
    this.eventLedger,
    this.firebaseBackend,
  });

  final PassengerButtonService? buttonService;
  final DemoAuthService? demoAuthService;
  final DemoDataStore? demoDataStore;
  final EventLedger? eventLedger;
  final FirebaseBackend? firebaseBackend;

  @override
  State<PassaGoApp> createState() => _PassaGoAppState();
}

class _PassaGoAppState extends State<PassaGoApp> {
  late final PassengerButtonService _button =
      widget.buttonService ?? RealBleButtonService();
  late final AppState _state = AppState(
    _button,
    ledger: widget.eventLedger ?? SqliteEventLedger(),
    authService: widget.demoAuthService,
    dataStore: widget.demoDataStore,
    firebaseBackend: widget.firebaseBackend,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_state.restoreDriverSession());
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
          home: _AuthEntry(state: _state),
        ),
      ),
    );
  }
}

class _AuthEntry extends StatelessWidget {
  const _AuthEntry({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        if (state.authLoading) {
          return const _AuthStatusScreen(
            message: 'Restoring your driver session...',
            loading: true,
          );
        }
        if (state.authRestoreError != null) {
          return _AuthStatusScreen(
            message: state.authRestoreError!,
            onRetry: state.retryRestoreDriverSession,
          );
        }
        return state.signedIn ? const ShiftGate() : const WelcomeScreen();
      },
    );
  }
}

class _AuthStatusScreen extends StatelessWidget {
  const _AuthStatusScreen({
    required this.message,
    this.loading = false,
    this.onRetry,
  });

  final String message;
  final bool loading;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (loading) const CircularProgressIndicator(),
                if (loading) const SizedBox(height: 16),
                Text(message, textAlign: TextAlign.center),
                if (onRetry != null) ...[
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: onRetry,
                    child: const Text('Retry'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
