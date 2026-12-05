import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passago_app/main.dart';
import 'package:passago_app/models.dart';
import 'package:passago_app/screens/schedule_screen.dart';
import 'package:passago_app/services/passenger_button_service.dart';
import 'package:passago_app/state/app_state.dart';
import 'package:passago_app/theme.dart';
import 'package:passago_app/screens/shift_gate.dart';
import 'package:passago_app/widgets/raise_quota_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('app opens on the Welcome screen', (tester) async {
    await tester.pumpWidget(PassaGoApp(
      buttonService: SimulatedButtonService(),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Fair passenger turns for every driver.'), findsOneWidget);
    expect(find.text('Choose Demo Driver'), findsOneWidget);
  });

  testWidgets('main tabs render and switch on a phone-sized viewport',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final state = AppState(SimulatedButtonService());
    addTearDown(state.dispose);
    await state.signInAs(state.demoAccounts.first);
    state.startShift(Shift.am, 30);

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          home: const ShiftGate(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.getSize(find.byType(IndexedStack)).height, greaterThan(0));
    expect(find.text('Priority Position'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Distribution'));
    await tester.pumpAndSettle();
    expect(find.text('Priority Queue'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Trips'));
    await tester.pumpAndSettle();
    expect(find.text('Trip Records'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('start-shift quota accepts a validated typed value',
      (tester) async {
    final state = AppState(SimulatedButtonService());
    addTearDown(state.dispose);
    await state.signInAs(state.demoAccounts.first);

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          home: const ScheduleScreen(),
        ),
      ),
    );

    final quotaField = find.byType(TextField);
    await tester.enterText(quotaField, '0');
    await tester.pump();
    expect(find.text('Enter a value from 1 to 99.'), findsOneWidget);

    await tester.enterText(quotaField, '42');
    await tester.pump();
    expect(find.text('Enter a value from 1 to 99.'), findsNothing);
    await tester.ensureVisible(find.text('Start Shift'));
    await tester.tap(find.text('Start Shift'));
    await tester.pumpAndSettle();
    expect(state.quota, 42);
  });

  testWidgets('raise-quota sheet accepts a validated typed value',
      (tester) async {
    final state = AppState(SimulatedButtonService());
    addTearDown(state.dispose);
    state.startShift(Shift.am, 30);

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showRaiseQuotaSheet(context, state),
                child: const Text('Open quota editor'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open quota editor'));
    await tester.pumpAndSettle();

    final quotaField = find.byType(TextField);
    await tester.enterText(quotaField, '100');
    await tester.pump();
    expect(find.text('Enter a value from 30 to 99.'), findsOneWidget);
    expect(state.quota, 30);

    await tester.enterText(quotaField, '45');
    await tester.pump();
    expect(find.text('New quota: 45 passengers'), findsOneWidget);
    await tester.ensureVisible(find.text('Save new quota'));
    await tester.tap(find.text('Save new quota'));
    await tester.pumpAndSettle();
    expect(state.quota, 45);
  });
}
