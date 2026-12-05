import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passago_app/main.dart';
import 'package:passago_app/data/demo_data_store.dart';
import 'package:passago_app/data/event_ledger.dart';
import 'package:passago_app/services/demo_auth_service.dart';
import 'package:passago_app/services/passenger_button_service.dart';
import 'package:passago_app/state/app_state.dart';
import 'package:passago_app/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the fixed demo roster contains six unique accounts', () async {
    final auth = DemoAuthService();
    await auth.seedAccounts();

    expect(DemoAuthService.accounts, hasLength(6));
    expect(
      DemoAuthService.accounts.map((account) => account.id).toSet(),
      hasLength(6),
    );
    expect(
      DemoAuthService.accounts.map((account) => account.bodyNumber),
      ['PG-001', 'PG-002', 'PG-003', 'PG-004', 'PG-005', 'PG-006'],
    );
  });

  test('every predefined account can be selected', () async {
    final state = AppState(
      SimulatedButtonService(),
      authService: DemoAuthService(),
      dataStore: DemoDataStore(),
      ledger: MemoryEventLedger(),
    );
    addTearDown(state.dispose);

    for (final account in DemoAuthService.accounts) {
      await state.signInAs(account);
      expect(state.signedIn, isTrue);
      expect(state.driverId, account.id);
      expect(state.driverName, account.displayName);
      expect(state.driverBodyNo, account.bodyNumber);
    }
  });

  testWidgets('the welcome flow offers all accounts and signs in locally',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(PassaGoApp(
      buttonService: SimulatedButtonService(),
      eventLedger: MemoryEventLedger(),
    ));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Choose Demo Driver'));
    await tester.tap(find.text('Choose Demo Driver'));
    await tester.pumpAndSettle();

    for (final account in DemoAuthService.accounts) {
      await tester.scrollUntilVisible(
        find.text(account.displayName),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.textContaining(account.id), findsOneWidget);
      expect(find.textContaining(account.bodyNumber), findsOneWidget);
    }
    expect(find.textContaining('DEMO ONLY'), findsOneWidget);

    await tester.drag(find.byType(Scrollable).last, const Offset(0, 1000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Demo Driver 1'));
    await tester.pumpAndSettle();
    final preferences = await SharedPreferences.getInstance();
    expect(
        preferences.getString('passago_demo_selected_account_v1'), 'driver_01');
    expect(find.text('Start Shift'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('driver records stay separate while the queue is shared', () async {
    final auth = DemoAuthService();
    final data = DemoDataStore();
    final state = AppState(
      SimulatedButtonService(),
      authService: auth,
      dataStore: data,
      ledger: MemoryEventLedger(),
    );
    addTearDown(state.dispose);

    await state.signInAs(DemoAuthService.accounts[0]);
    state.startShift(Shift.am, 10);
    expect(state.joinQueue(), isTrue);
    await state.signInAs(DemoAuthService.accounts[1]);
    state.startShift(Shift.pm, 12);
    expect(state.joinQueue(), isTrue);

    expect(state.line.map((entry) => entry.id), ['driver_01', 'driver_02']);
    expect(state.nextInLine?.id, 'driver_01');

    expect(state.registerPassenger(fromButton: false), RegisterResult.counted);
    state.endTrip();
    await state.signInAs(DemoAuthService.accounts[0]);
    expect(state.shiftPassengers, 0);
    expect(state.shift, Shift.am);
    expect(state.quota, 10);
    expect(state.phase, DriverPhase.inQueue);
    expect(state.line.map((entry) => entry.id), ['driver_01']);

    await state.signInAs(DemoAuthService.accounts[1]);
    expect(state.shiftPassengers, 1);
    expect(state.shift, Shift.pm);
    expect(state.quota, 12);
    expect(state.trips, hasLength(1));
  });

  test('the selected driver and shared queue restore after app restart',
      () async {
    final auth = DemoAuthService();
    final data = DemoDataStore();
    final firstState = AppState(
      SimulatedButtonService(),
      authService: auth,
      dataStore: data,
      ledger: MemoryEventLedger(),
    );
    await firstState.signInAs(DemoAuthService.accounts.first);
    firstState.startShift(Shift.am, 8);
    firstState.joinQueue();

    final restoredState = AppState(
      SimulatedButtonService(),
      authService: DemoAuthService(),
      dataStore: data,
      ledger: MemoryEventLedger(),
    );
    addTearDown(firstState.dispose);
    addTearDown(restoredState.dispose);
    await restoredState.restoreDriverSession();

    expect(restoredState.driverId, 'driver_01');
    expect(restoredState.phase, DriverPhase.inQueue);
    expect(restoredState.line.map((entry) => entry.id), ['driver_01']);
  });

  test('a pending press owned by another driver cannot be reassigned',
      () async {
    final auth = DemoAuthService();
    final button = SimulatedButtonService();
    final state = AppState(
      button,
      authService: auth,
      dataStore: DemoDataStore(),
      ledger: MemoryEventLedger(),
    );
    addTearDown(state.dispose);

    await state.signInAs(DemoAuthService.accounts.first);
    state.startShift(Shift.am, 10);
    final originalShift = state.activeShiftId!;
    await button.disconnect();
    button.press(eventShiftId: originalShift);

    await state.signOut();
    await state.signInAs(DemoAuthService.accounts[1]);
    state.startShift(Shift.pm, 10);
    await button.connect();
    await Future<void>.delayed(Duration.zero);

    expect(state.pendingEventBelongsToAnotherDriver, isTrue);
    expect(state.shiftPassengers, 0);
    await expectLater(
      state.reassignPendingMismatchToCurrentShift(),
      throwsA(isA<StateError>()),
    );
  });
}
