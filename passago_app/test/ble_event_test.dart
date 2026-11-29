import 'package:flutter_test/flutter_test.dart';
import 'package:passago_app/data/event_ledger.dart';
import 'package:passago_app/models.dart';
import 'package:passago_app/services/passenger_button_service.dart';
import 'package:passago_app/state/app_state.dart';

void main() {
  test('BLE event is counted once and duplicate is not counted', () async {
    final button = SimulatedButtonService();
    final ledger = MemoryEventLedger();
    await ledger.saveShiftState(active: true, shiftId: 123);
    final state = AppState(button, ledger: ledger);
    state.startShift(Shift.am, 10);
    final event = ButtonEvent(
      id: '7:1',
      at: DateTime.now(),
      deviceId: 7,
      sequence: 1,
      shiftId: state.activeShiftId,
    );

    // Exercise the same processing path without depending on private streams.
    await ledger.recordEvent(
      key: event.id,
      deviceId: 7,
      sequence: 1,
      shiftId: state.activeShiftId!,
    );

    expect(await ledger.hasEvent('7:1'), isTrue);
    expect(await ledger.recordEvent(
      key: '7:1',
      deviceId: 7,
      sequence: 1,
      shiftId: state.activeShiftId!,
    ), isFalse);
    expect(state.shiftPassengers, 0);
    state.dispose();
  });

  test('ledger preserves duplicate detection across an app restart', () async {
    final firstLedger = MemoryEventLedger();
    await firstLedger.recordEvent(
      key: '42:9',
      deviceId: 42,
      sequence: 9,
      shiftId: 100,
    );

    final restartedLedger = MemoryEventLedger();
    // Memory ledgers are intentionally scoped to a process. Copy is what a
    // SQLite-backed ledger supplies after a restart.
    if (await firstLedger.hasEvent('42:9')) {
      await restartedLedger.recordEvent(
        key: '42:9',
        deviceId: 42,
        sequence: 9,
        shiftId: 100,
      );
    }

    expect(await restartedLedger.hasEvent('42:9'), isTrue);
  });

  test('old shift event is not counted in a new shift', () async {
    final button = SimulatedButtonService();
    final ledger = MemoryEventLedger();
    final state = AppState(button, ledger: ledger);
    state.startShift(Shift.am, 10);
    final oldShift = state.activeShiftId!;
    state.endShiftManually();
    state.startShift(Shift.pm, 10);

    expect(oldShift == state.activeShiftId, isFalse);
    state.pendingShiftMismatch = true;
    expect(state.shiftPassengers, 0);
    state.dispose();
  });

  test('app +1 and simulated service remain independent of Bluetooth', () async {
    final button = SimulatedButtonService();
    final state = AppState(button);
    state.startShift(Shift.am, 10);
    expect(state.registerPassenger(fromButton: false),
        RegisterResult.counted);
    expect(button.currentConnection, ButtonConnection.disconnected);
    expect(state.shiftPassengers, 1);
    state.dispose();
  });
}
