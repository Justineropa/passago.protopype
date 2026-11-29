import 'dart:async';

/// State of the link between the phone and the ESP32 push-button.
enum ButtonConnection { disconnected, connecting, connected, reconnecting }

/// One press of the physical button.
///
/// [id] must be unique for every press. The app uses it to ignore duplicates,
/// for example when the ESP32 re-sends an event after a Bluetooth reconnect.
class ButtonEvent {
  const ButtonEvent({
    required this.id,
    required this.at,
    this.deviceId,
    this.sequence,
    this.shiftId,
  });

  final String id;
  final DateTime at;
  final int? deviceId;
  final int? sequence;
  final int? shiftId;
}

class DiscoveredButtonDevice {
  const DiscoveredButtonDevice({
    required this.id,
    required this.name,
  });

  final String id;
  final String name;
}

/// The only thing the rest of the app knows about the hardware.
///
/// Phase 3 of the plan adds a real implementation of this interface that talks
/// to the ESP32-C3 over Bluetooth Low Energy (phone = central, ESP32 =
/// peripheral). Nothing else in the app has to change when that happens.
///
/// Intended flow (from the project handoff):
///   1. Driver presses the button -> ESP32 sends a [ButtonEvent] with a unique id.
///   2. The app records the passenger.
///   3. The app calls [acknowledge] with that id.
///   4. The ESP32 shows REGISTERED on the OLED only after the acknowledgment.
abstract class PassengerButtonService {
  Stream<ButtonEvent> get events;
  Stream<ButtonConnection> get connection;
  Stream<DiscoveredButtonDevice> get discoveries;
  Stream<String> get scanErrors;
  Stream<String> get scanDiagnostics;
  ButtonConnection get currentConnection;

  /// Battery of the handlebar device in percent, or null when unknown.
  int? get batteryPercent;

  Future<void> connect();
  Future<void> disconnect();
  Future<void> startScan({Duration timeout});
  Future<void> stopScan();
  Future<void> connectTo(String deviceId);
  Future<void> syncShift({required bool active, required int shiftId});

  /// Tell the device that the app has recorded the event with [eventId].
  Future<void> acknowledge(String eventId);

  void dispose();
}

/// A fake device so the app can be tested without hardware.
/// It behaves like the real one will: connects after a short delay, emits
/// events with unique ids, and records which events were acknowledged.
class SimulatedButtonService implements PassengerButtonService {
  final _events = StreamController<ButtonEvent>.broadcast();
  final _connection = StreamController<ButtonConnection>.broadcast();

  ButtonConnection _current = ButtonConnection.disconnected;
  int _sequence = 0;
  ButtonEvent? _lastEvent;
  Timer? _reconnectTimer;

  /// Ids the app has acknowledged. Useful for checking behavior in tests.
  final Set<String> acknowledged = {};
  final List<({bool active, int shiftId})> synchronizedShifts = [];

  @override
  Stream<ButtonEvent> get events => _events.stream;

  @override
  Stream<ButtonConnection> get connection => _connection.stream;
  final _discoveries = StreamController<DiscoveredButtonDevice>.broadcast();
  final _scanErrors = StreamController<String>.broadcast();
  final _scanDiagnostics = StreamController<String>.broadcast();

  @override
  Stream<DiscoveredButtonDevice> get discoveries => _discoveries.stream;
  @override
  Stream<String> get scanErrors => _scanErrors.stream;
  @override
  Stream<String> get scanDiagnostics => _scanDiagnostics.stream;

  @override
  ButtonConnection get currentConnection => _current;

  // Placeholder value. A real device reports its own battery.
  @override
  int? get batteryPercent => (_current == ButtonConnection.connected ||
          _current == ButtonConnection.reconnecting)
      ? 94
      : null;

  void _setConnection(ButtonConnection value) {
    _current = value;
    if (!_connection.isClosed) _connection.add(value);
  }

  @override
  Future<void> connect() async {
    if (_current != ButtonConnection.disconnected) return;
    _setConnection(ButtonConnection.connecting);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    // The user may have disconnected while we were "connecting".
    if (_current == ButtonConnection.connecting) {
      _setConnection(ButtonConnection.connected);
    }
  }

  @override
  Future<void> disconnect() async {
    _reconnectTimer?.cancel();
    if (_current == ButtonConnection.disconnected) return;
    _setConnection(ButtonConnection.disconnected);
  }

  @override
  Future<void> startScan(
      {Duration timeout = const Duration(seconds: 15)}) async {}
  @override
  Future<void> stopScan() async {}
  @override
  Future<void> connectTo(String deviceId) async => connect();
  @override
  Future<void> syncShift({required bool active, required int shiftId}) async {
    synchronizedShifts.add((active: active, shiftId: shiftId));
  }

  /// Demo helper: the link drops, then comes back after a few seconds.
  void dropConnection({Duration comeBackAfter = const Duration(seconds: 4)}) {
    if (_current != ButtonConnection.connected) return;
    _setConnection(ButtonConnection.reconnecting);
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(comeBackAfter, () {
      if (_current == ButtonConnection.reconnecting) {
        _setConnection(ButtonConnection.connected);
      }
    });
  }

  /// Pretend the driver pressed the physical button.
  /// Returns false if the device is not connected (nothing is sent).
  bool press() {
    if (_current != ButtonConnection.connected) return false;
    _sequence++;
    final event = ButtonEvent(id: 'sim-$_sequence', at: DateTime.now());
    _lastEvent = event;
    _events.add(event);
    return true;
  }

  /// Pretend the device re-sent its last event (this happens after a
  /// Bluetooth reconnect). The app must count it only once.
  bool resendLast() {
    final last = _lastEvent;
    if (last == null || _current != ButtonConnection.connected) return false;
    _events.add(last);
    return true;
  }

  @override
  Future<void> acknowledge(String eventId) async {
    acknowledged.add(eventId);
  }

  @override
  void dispose() {
    _reconnectTimer?.cancel();
    _discoveries.close();
    _scanErrors.close();
    _scanDiagnostics.close();
    _events.close();
    _connection.close();
  }
}
