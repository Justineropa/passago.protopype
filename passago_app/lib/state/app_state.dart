import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/mock_data.dart';
import '../data/event_ledger.dart';
import '../logic/queue_logic.dart';
import '../models.dart';
import '../services/auth_service.dart';
import '../services/passenger_button_service.dart';

/// What happened when a passenger registration was attempted.
enum RegisterResult {
  /// Counted.
  counted,

  /// No shift is active, so nothing can be recorded.
  noShift,

  /// The same device press arrived twice. Counted once.
  duplicate,

  /// An app tap right after a device press. Treated as the same passenger.
  sameAsDevicePress,
}

/// Everything the screens share: the signed-in driver, the shift and quota,
/// the driver's phase (idle / in queue / on trip / on break), the queue,
/// the trip history and the Bluetooth button.
///
/// The main rules (from the agreed workflow):
///  * A passenger registration comes from the physical button or the +1
///    button in the app. The app button works with no device at all.
///  * The FIRST registration starts a trip. The driver leaves the queue
///    (if in it) and the app shows Trip mode. A street pickup works the same.
///  * The driver ends the trip. Then the driver is idle and may join the queue
///    again by scanning the terminal QR code.
///  * The shift ends when the quota is reached (after the current trip), when
///    the driver ends it, or when the scheduled hours run out.
class AppState extends ChangeNotifier {
  AppState(
    this._button, {
    DateTime Function()? clock,
    EventLedger? ledger,
    AuthService? auth,
  })  : _ledger = ledger ?? MemoryEventLedger(),
        _auth = auth,
        _now = clock ?? DateTime.now {
    _trips = MockData.history(_now());
    _eventSub = _button.events.listen(_onButtonEvent);
    _connectionSub = _button.connection.listen(_onButtonConnectionChanged);
    unawaited(_restoreThemeMode());
  }

  final PassengerButtonService _button;
  final EventLedger _ledger;
  final AuthService? _auth;
  final DateTime Function() _now;
  late final StreamSubscription<ButtonEvent> _eventSub;
  late final StreamSubscription<ButtonConnection> _connectionSub;

  /// An app tap this soon after a device press is ignored (same passenger).
  static const doubleCountWindow = Duration(seconds: 2);

  // ---------------------------------------------------------------- session
  bool signedIn = false;
  String driverName = MockData.driverName;
  String driverBodyNo = MockData.driverBodyNo;
  String? driverEmail;
  String? driverUid;

  /// Whether real accounts are available (false in tests and if Firebase
  /// could not start).
  bool get accountsAvailable => _auth != null;

  void _applyAccount(DriverAccount account) {
    driverUid = account.uid;
    driverName = account.name;
    driverBodyNo = account.bodyNo;
    driverEmail = account.email;
    signedIn = true;
    notifyListeners();
  }

  /// Logs in. Returns null on success, or a message to show the driver.
  Future<String?> logIn({
    required String email,
    required String password,
  }) async {
    final auth = _auth;
    if (auth == null) return 'Accounts are not available right now.';
    try {
      _applyAccount(await auth.signIn(email: email, password: password));
      return null;
    } on AuthException catch (e) {
      return e.message;
    }
  }

  /// Creates an account and logs in. Returns null on success, or a message.
  Future<String?> register({
    required String name,
    required String bodyNo,
    required String email,
    required String password,
  }) async {
    final auth = _auth;
    if (auth == null) return 'Accounts are not available right now.';
    try {
      _applyAccount(await auth.signUp(
        name: name,
        bodyNo: bodyNo,
        email: email,
        password: password,
      ));
      return null;
    } on AuthException catch (e) {
      return e.message;
    }
  }

  /// Sends a reset email. Returns null on success, or a message.
  Future<String?> sendPasswordReset(String email) async {
    final auth = _auth;
    if (auth == null) return 'Accounts are not available right now.';
    try {
      await auth.sendPasswordReset(email);
      return null;
    } on AuthException catch (e) {
      return e.message;
    }
  }

  /// Picks up the driver who is still signed in from last time.
  Future<void> restoreSession() async {
    final auth = _auth;
    if (auth == null) return;
    try {
      final account = await auth.restoreSession();
      if (account != null && !_disposed) _applyAccount(account);
    } on Object {
      // Stay signed out; the driver can log in again.
    }
  }

  void _endAccountSession() {
    final auth = _auth;
    if (auth != null) {
      unawaited(auth.signOut().catchError((Object _) {}));
    }
  }
  ThemeMode themeMode = ThemeMode.system;
  String? themePreferenceError;
  bool _disposed = false;

  Future<void> _restoreThemeMode() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = preferences.getString('appearance_theme_mode');
      for (final mode in ThemeMode.values) {
        if (mode.name == saved) {
          themeMode = mode;
          if (!_disposed) notifyListeners();
          return;
        }
      }
    } catch (error) {
      themePreferenceError = 'Could not load appearance setting: $error';
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    themePreferenceError = null;
    notifyListeners();

    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setString(
        'appearance_theme_mode',
        mode.name,
      );
      if (!saved) throw StateError('The preference was not saved');
    } catch (error) {
      themePreferenceError = 'Could not save appearance setting: $error';
      if (!_disposed) notifyListeners();
      rethrow;
    }
  }

  /// Which bottom tab is open (0 Dashboard, 1 Distribution, 2 Trips).
  int tabIndex = 0;

  /// Settings: larger text for easier reading.
  bool largeText = false;

  void setLargeText(bool value) {
    largeText = value;
    notifyListeners();
  }

  void setTab(int index) {
    tabIndex = index;
    notifyListeners();
  }

  void signIn() {
    signedIn = true;
    notifyListeners();
  }

  void signOut() {
    _clearShift();
    summary = null;
    _endAccountSession();
    signedIn = false;
    tabIndex = 0;
    _button.disconnect();
    notifyListeners();
  }

  // ------------------------------------------------------------------ shift
  Shift? _shift;
  int? _activeShiftId;
  int? get activeShiftId => _activeShiftId;
  int quota = 0;
  int shiftPassengers = 0;
  int shiftTripCount = 0;
  DateTime? _shiftStartedAt;
  bool _startedInsideWindow = false;
  Timer? _scheduleTimer;
  DriverPhase phase = DriverPhase.idle;

  /// Set when a shift ends, until the driver taps Done.
  ShiftSummary? summary;

  Shift? get shift => _shift;
  bool get shiftActive => _shift != null;
  DateTime? get shiftStartedAt => _shiftStartedAt;
  bool get quotaReached => shiftActive && shiftPassengers >= quota;

  Duration get onDuty => _shiftStartedAt == null
      ? Duration.zero
      : _now().difference(_shiftStartedAt!);

  /// Starts a shift. Passenger counts reset at shift start.
  void startShift(Shift shift, int quota) {
    final now = _now();
    final random = Random.secure();
    final a = random.nextInt(0x7fffffff);
    final b = random.nextInt(0x7fffffff);
    _activeShiftId = (a * 0x40000000) + b;
    final shiftId = _activeShiftId!;
    pendingMismatchResolutionInProgress = false;
    _reassigningPendingPresses = false;
    unawaited(_ledger.saveShiftState(active: true, shiftId: shiftId));
    unawaited(_button.syncShift(active: true, shiftId: shiftId));
    unawaited(_button.syncTrip(active: false));
    _shift = shift;
    this.quota = quota < 1 ? 1 : quota;
    shiftPassengers = 0;
    shiftTripCount = 0;
    _shiftStartedAt = now;
    // The shift only ends by itself at its scheduled end time if the driver
    // started it inside its scheduled hours. This keeps demos from ending
    // immediately when a shift is started outside its hours.
    _startedInsideWindow =
        now.hour >= shift.startHour && now.hour < shift.endHour;
    phase = DriverPhase.idle;
    _line = MockData.sampleLine();
    _handledEventIds.clear();
    _lastButtonAt = null;
    _tripStartedAt = null;
    tripPassengers = 0;
    summary = null;
    tabIndex = 0;
    _scheduleTimer?.cancel();
    _scheduleTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => checkScheduledEnd(),
    );
    unawaited(_button.syncShiftProgress(
      passengers: shiftPassengers,
      quota: this.quota,
    ));
    notifyListeners();
  }

  /// The quota can only go up during a shift.
  bool raiseQuota(int newQuota) {
    if (!shiftActive || newQuota <= quota) return false;
    quota = newQuota;
    unawaited(_button.syncShiftProgress(
      passengers: shiftPassengers,
      quota: quota,
    ));
    notifyListeners();
    return true;
  }

  /// Ends the shift on the driver's request. Not possible during a trip.
  bool endShiftManually() {
    if (!shiftActive || phase == DriverPhase.onTrip) return false;
    _endShift(ShiftEndReason.manual);
    return true;
  }

  /// Ends the shift if its scheduled hours have run out (and no trip is in
  /// progress). Called every 30 seconds while a shift is active.
  void checkScheduledEnd() {
    if (!shiftActive || phase == DriverPhase.onTrip) return;
    if (_scheduleElapsed()) _endShift(ShiftEndReason.scheduledHours);
  }

  bool _scheduleElapsed() {
    final started = _shiftStartedAt;
    final shift = _shift;
    if (!_startedInsideWindow || started == null || shift == null) return false;
    final end =
        DateTime(started.year, started.month, started.day, shift.endHour);
    return !_now().isBefore(end);
  }

  void _endShift(ShiftEndReason reason) {
    final shift = _shift;
    final started = _shiftStartedAt;
    if (shift == null || started == null) return;
    summary = ShiftSummary(
      driverName: driverName,
      bodyNo: driverBodyNo,
      shift: shift,
      quota: quota,
      passengers: shiftPassengers,
      trips: shiftTripCount,
      duration: _now().difference(started),
      reason: reason,
    );
    _clearShift();
    notifyListeners();
  }

  /// Done on the shift summary screen.
  void dismissSummary() {
    summary = null;
    notifyListeners();
  }

  void _clearShift() {
    pendingMismatchResolutionInProgress = false;
    _reassigningPendingPresses = false;
    unawaited(_button.syncShift(active: false, shiftId: _activeShiftId ?? 0));
    unawaited(_button.syncTrip(active: false));
    unawaited(_button.syncShiftProgress(passengers: 0, quota: 0));
    unawaited(_ledger.saveShiftState(active: false, shiftId: _activeShiftId));
    _activeShiftId = null;
    _scheduleTimer?.cancel();
    _scheduleTimer = null;
    _shift = null;
    quota = 0;
    shiftPassengers = 0;
    shiftTripCount = 0;
    _shiftStartedAt = null;
    _startedInsideWindow = false;
    phase = DriverPhase.idle;
    _line = [];
    _tripStartedAt = null;
    tripPassengers = 0;
  }

  // ------------------------------------------------------------------ queue
  List<QueueEntry> _line = [];

  /// The terminal line ranked by fewest passengers served (includes the
  /// driver when in queue). Ties keep arrival order.
  List<QueueEntry> get line => List.unmodifiable(rankLine(_line));

  /// Who goes next: the first driver in the ranked line.
  QueueEntry? get nextInLine => pickNext(_line);

  int? get myPosition => positionOf(_line, _myId);

  static const _myId = 'me';

  /// Joins the end of the line. The terminal QR scan must succeed first
  /// (that check is done by the QR screen).
  bool joinQueue() {
    if (!shiftActive) return false;
    if (phase != DriverPhase.idle && phase != DriverPhase.onBreak) return false;
    _line.add(QueueEntry(
      id: _myId,
      name: driverName,
      bodyNo: driverBodyNo,
      passengers: shiftPassengers,
      isMe: true,
    ));
    phase = DriverPhase.inQueue;
    notifyListeners();
    return true;
  }

  void leaveQueue() {
    if (phase != DriverPhase.inQueue) return;
    _line.removeWhere((e) => e.id == _myId);
    phase = DriverPhase.idle;
    notifyListeners();
  }

  /// Break on or off. Starting a break removes the driver from the queue.
  void setBreak(bool onBreak) {
    if (!shiftActive || phase == DriverPhase.onTrip) return;
    if (onBreak) {
      _line.removeWhere((e) => e.id == _myId);
      phase = DriverPhase.onBreak;
    } else if (phase == DriverPhase.onBreak) {
      phase = DriverPhase.idle;
    }
    notifyListeners();
  }

  // ------------------------------------------------------- counting and trips
  final Set<String> _handledEventIds = {};
  DateTime? _lastButtonAt;
  DateTime? _tripStartedAt;
  TripOrigin _tripOrigin = TripOrigin.street;
  int tripPassengers = 0;

  TripOrigin get tripOrigin => _tripOrigin;
  DateTime? get tripStartedAt => _tripStartedAt;
  bool pendingShiftMismatch = false;
  ButtonEvent? pendingMismatchEvent;
  bool pendingMismatchResolutionInProgress = false;
  bool _reassigningPendingPresses = false;

  /// Registers one passenger, from the physical button ([fromButton]) or the
  /// +1 button in the app. The first registration starts a trip.
  RegisterResult registerPassenger({
    required bool fromButton,
    String? eventId,
  }) {
    if (!shiftActive) return RegisterResult.noShift;
    final now = _now();

    if (fromButton) {
      if (eventId != null && !_handledEventIds.add(eventId)) {
        return RegisterResult.duplicate;
      }
      _lastButtonAt = now;
    } else {
      // With the device connected, a tap right after a device press is the
      // same passenger, not a new one.
      final last = _lastButtonAt;
      if (_button.currentConnection == ButtonConnection.connected &&
          last != null &&
          now.difference(last) < doubleCountWindow) {
        return RegisterResult.sameAsDevicePress;
      }
    }

    if (phase != DriverPhase.onTrip) {
      // The first registration starts a trip.
      _tripOrigin = phase == DriverPhase.inQueue
          ? TripOrigin.terminal
          : TripOrigin.street;
      if (phase == DriverPhase.inQueue) dispatch(_line, _myId);
      phase = DriverPhase.onTrip;
      unawaited(_button.syncTrip(active: true));
      _tripStartedAt = now;
      tripPassengers = 0;
    }

    tripPassengers++;
    shiftPassengers++;
    unawaited(_button.syncShiftProgress(
      passengers: shiftPassengers,
      quota: quota,
    ));
    notifyListeners();
    return RegisterResult.counted;
  }

  /// Ends the current trip and records it. If the quota was reached (or the
  /// scheduled hours ran out) during the trip, the shift ends now.
  void endTrip() {
    final shift = _shift;
    if (phase != DriverPhase.onTrip || shift == null) return;
    final started = _tripStartedAt ?? _now();
    var minutes = _now().difference(started).inMinutes;
    if (minutes < 1) minutes = 1;

    _trips.insert(
      0,
      TripRecord(
        startedAt: started,
        minutes: minutes,
        passengers: tripPassengers,
        origin: _tripOrigin,
        shift: shift,
      ),
    );
    shiftTripCount++;
    tripPassengers = 0;
    _tripStartedAt = null;
    phase = DriverPhase.idle;
    unawaited(_button.syncTrip(active: false));

    if (quotaReached) {
      _endShift(ShiftEndReason.quotaReached);
    } else if (_scheduleElapsed()) {
      _endShift(ShiftEndReason.scheduledHours);
    } else {
      notifyListeners();
    }
  }

  // ---------------------------------------------------------- trip history
  List<TripRecord> _trips = [];

  /// All recorded trips, newest first (earlier sample trips included).
  List<TripRecord> get trips => List.unmodifiable(_trips);

  // ------------------------------------------------------- Bluetooth button
  ButtonConnection get connection => _button.currentConnection;
  int? get batteryPercent => _button.batteryPercent;
  bool get lowBattery => batteryPercent != null && batteryPercent! < 20;

  void _onButtonConnectionChanged(ButtonConnection connection) {
    if (connection == ButtonConnection.connected) {
      unawaited(_button.syncShift(
        active: shiftActive,
        shiftId: _activeShiftId ?? 0,
      ));
      unawaited(_button.syncTrip(active: phase == DriverPhase.onTrip));
      unawaited(_button.syncShiftProgress(
        passengers: shiftPassengers,
        quota: quota,
      ));
    } else if (pendingMismatchResolutionInProgress) {
      pendingMismatchResolutionInProgress = false;
      _reassigningPendingPresses = false;
    }
    notifyListeners();
  }

  /// The explanation screens are shown once per session, before the system
  /// permission request (added with the real Bluetooth and camera code).
  bool bluetoothExplained = false;
  bool cameraExplained = false;

  Future<void> connectButton() => _button.connect();
  PassengerButtonService get buttonService => _button;

  Future<void> disconnectButton() async {
    await _button.disconnect();
    notifyListeners();
  }

  Future<void> discardPendingMismatch() async {
    final event = pendingMismatchEvent;
    if (event == null) return;
    final deviceId = event.deviceId;
    final sequence = event.sequence;
    final key =
        deviceId != null && sequence != null ? '$deviceId:$sequence' : event.id;

    await _button.discard(key);
    if (pendingMismatchEvent?.id == event.id) {
      pendingShiftMismatch = false;
      pendingMismatchEvent = null;
    }
    notifyListeners();
  }

  Future<void> reassignPendingMismatchToCurrentShift() async {
    final shiftId = _activeShiftId;
    if (!shiftActive || shiftId == null) {
      throw StateError(
          'Start an active shift before reassigning saved presses');
    }
    if (pendingMismatchEvent == null) return;
    if (pendingMismatchEvent!.isTripEnd) {
      throw StateError(
          'A saved trip-end request cannot be moved to another shift');
    }
    if (connection != ButtonConnection.connected) {
      throw StateError('Connect the button before reassigning saved presses');
    }
    if (pendingMismatchResolutionInProgress) return;

    pendingMismatchResolutionInProgress = true;
    _reassigningPendingPresses = true;
    notifyListeners();
    try {
      await _button.reassignPendingToShift(shiftId);
    } catch (error) {
      pendingMismatchResolutionInProgress = false;
      _reassigningPendingPresses = false;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> discardAllPendingMismatch() async {
    if (pendingMismatchEvent == null) return;
    if (connection != ButtonConnection.connected) {
      throw StateError('Connect the button before discarding saved presses');
    }
    if (pendingMismatchResolutionInProgress) return;

    pendingMismatchResolutionInProgress = true;
    notifyListeners();
    try {
      await _button.discardAllPending();
      pendingShiftMismatch = false;
      pendingMismatchEvent = null;
      pendingMismatchResolutionInProgress = false;
      _reassigningPendingPresses = false;
      notifyListeners();
    } catch (error) {
      pendingMismatchResolutionInProgress = false;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> _onButtonEvent(ButtonEvent event) async {
    final activeShiftId = _activeShiftId;
    if (pendingMismatchResolutionInProgress &&
        (!shiftActive ||
            activeShiftId == null ||
            event.shiftId != activeShiftId)) {
      return;
    }
    if (!shiftActive || activeShiftId == null) {
      pendingMismatchEvent = event;
      pendingShiftMismatch = true;
      notifyListeners();
      return;
    }
    if (event.shiftId != null && event.shiftId != activeShiftId) {
      if (pendingMismatchResolutionInProgress) return;
      pendingShiftMismatch = true;
      pendingMismatchEvent = event;
      notifyListeners();
      return;
    }
    if (_reassigningPendingPresses) {
      _reassigningPendingPresses = false;
      pendingMismatchResolutionInProgress = false;
    }

    final deviceId = event.deviceId;
    final sequence = event.sequence;
    final key =
        deviceId != null && sequence != null ? '$deviceId:$sequence' : event.id;
    bool exists;
    try {
      exists = await _ledger.hasEvent(key);
    } catch (_) {
      return;
    }
    if (exists) {
      if (event.isTripEnd) {
        await _button.syncTrip(active: false);
      } else {
        await _button.acknowledge(key);
      }
      pendingShiftMismatch = false;
      pendingMismatchEvent = null;
      notifyListeners();
      return;
    }

    if (deviceId != null && sequence != null) {
      bool recorded;
      try {
        recorded = await _ledger.recordEvent(
          key: key,
          deviceId: deviceId,
          sequence: sequence,
          shiftId: event.shiftId ?? activeShiftId,
        );
      } catch (_) {
        return;
      }
      if (!recorded) {
        if (event.isTripEnd) {
          await _button.syncTrip(active: false);
        } else {
          await _button.acknowledge(key);
        }
        return;
      }
    } else {
      // Legacy or simulated event: the in-memory Set remains a compatibility
      // guard, while SQLite is used for real BLE events.
    }

    if (event.isTripEnd) {
      pendingShiftMismatch = false;
      pendingMismatchEvent = null;
      if (phase == DriverPhase.onTrip) {
        endTrip();
      } else {
        await _button.syncTrip(active: false);
        notifyListeners();
      }
      return;
    }

    final result = registerPassenger(fromButton: true, eventId: event.id);
    // Acknowledge only once the press is recorded (or was already recorded).
    if (result == RegisterResult.counted ||
        result == RegisterResult.duplicate) {
      pendingShiftMismatch = false;
      pendingMismatchEvent = null;
      await _button.acknowledge(key);
      notifyListeners();
    }
  }

  // ------------------------------------------------------------ demo tools
  int _cycleCount = 0;

  /// Demo: another driver loads a passenger and leaves the front of the line,
  /// and a driver comes back at the end with a few more passengers.
  void simulateDriverCycle() {
    if (!shiftActive) return;
    final others = _line.where((e) => !e.isMe).toList();
    if (others.isEmpty) return;
    final picked = pickNext(others);
    final QueueEntry chosen = picked ?? others.first;
    dispatch(_line, chosen.id);
    _cycleCount++;
    _line.add(QueueEntry(
      id: chosen.id,
      name: chosen.name,
      bodyNo: chosen.bodyNo,
      passengers: chosen.passengers + 1 + (_cycleCount % 3),
    ));
    notifyListeners();
  }

  /// Demo: the Bluetooth link drops, then returns after a few seconds.
  void simulateConnectionLoss() {
    final service = _button;
    if (service is SimulatedButtonService) service.dropConnection();
  }

  /// Demo: back to the start (signed out, sample data restored).
  void resetDemo() {
    _clearShift();
    summary = null;
    _trips = MockData.history(_now());
    _endAccountSession();
    signedIn = false;
    tabIndex = 0;
    _button.disconnect();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _scheduleTimer?.cancel();
    _eventSub.cancel();
    _connectionSub.cancel();
    _button.dispose();
    super.dispose();
  }
}

/// Gives every screen access to [AppState] with `AppScope.of(context)`.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({
    super.key,
    required AppState state,
    required super.child,
  }) : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found above this widget');
    return scope!.notifier!;
  }
}
