import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/demo_data_store.dart';
import '../data/event_ledger.dart';
import '../logic/queue_logic.dart';
import '../models.dart';
import '../services/demo_auth_service.dart';
import '../services/passenger_button_service.dart';
import '../services/firebase_backend.dart';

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
    DemoAuthService? authService,
    DemoDataStore? dataStore,
    FirebaseBackend? firebaseBackend,
  })  : _ledger = ledger ?? MemoryEventLedger(),
        _authService = authService ?? DemoAuthService(),
        _dataStore = dataStore ?? DemoDataStore(),
        _firebaseBackend = firebaseBackend,
        _now = clock ?? DateTime.now {
    _driverId = DemoAuthService.accounts.first.id;
    driverName = DemoAuthService.accounts.first.displayName;
    driverBodyNo = DemoAuthService.accounts.first.bodyNumber;
    _line = [];
    _eventSub = _button.events.listen(_onButtonEvent);
    _connectionSub = _button.connection.listen(_onButtonConnectionChanged);
    unawaited(_restoreThemeMode());
    _startFirebaseSubscriptions();
  }

  final PassengerButtonService _button;
  final EventLedger _ledger;
  final DemoAuthService _authService;
  final DemoDataStore _dataStore;
  final FirebaseBackend? _firebaseBackend;
  final DateTime Function() _now;
  late final StreamSubscription<ButtonEvent> _eventSub;
  late final StreamSubscription<ButtonConnection> _connectionSub;
  StreamSubscription<List<DemoAccount>>? _firebaseAccountSub;
  StreamSubscription<List<QueueEntry>>? _firebaseQueueSub;
  StreamSubscription<String?>? _firebaseDispatchSub;
  StreamSubscription<Map<String, dynamic>?>? _firebaseDriverSub;
  List<DemoAccount> _firebaseAccounts = [];
  String? _currentDispatchDriverId;
  bool dispatchInProgress = false;
  Timer? _passengerSyncTimer;
  bool _syncingPassengerOutbox = false;

  /// An app tap this soon after a device press is ignored (same passenger).
  static const doubleCountWindow = Duration(seconds: 2);

  // ---------------------------------------------------------------- session
  bool signedIn = false;
  bool authLoading = false;
  String? authRestoreError;
  String driverName = '';
  String driverBodyNo = '';
  String _driverId = '';
  DemoAccount? _activeAccount;
  String get driverId => _driverId;
  DemoAccount? get activeAccount => _activeAccount;
  String? get firebaseInitializationError =>
      _firebaseBackend?.initializationError;
  bool get firebaseConfigured => _firebaseBackend?.isReady ?? false;
  List<DemoAccount> get demoAccounts =>
      _firebaseAccounts.isEmpty ? DemoAuthService.accounts : _firebaseAccounts;
  String? dataPersistenceError;
  bool pendingEventBelongsToAnotherDriver = false;
  ThemeMode themeMode = ThemeMode.system;
  String? themePreferenceError;
  bool _disposed = false;
  int _sessionOperation = 0;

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

  void _startFirebaseSubscriptions() {
    final backend = _firebaseBackend;
    if (backend == null) return;
    if (!backend.isReady) {
      dataPersistenceError = backend.initializationError;
      if (!_disposed) notifyListeners();
      return;
    }
    unawaited(_firebaseAccountSub?.cancel());
    unawaited(_firebaseQueueSub?.cancel());
    unawaited(_firebaseDispatchSub?.cancel());
    _firebaseAccountSub = backend.watchAccounts().listen(
      (accounts) {
        _firebaseAccounts = accounts;
        if (!_disposed) notifyListeners();
      },
      onError: (Object error) {
        dataPersistenceError =
            'Could not synchronize demo driver accounts: $error';
        if (!_disposed) notifyListeners();
      },
    );
    _firebaseQueueSub = backend.watchQueue().listen(
      (queue) {
        _line = [
          for (final entry in queue)
            QueueEntry(
              id: entry.id,
              name: entry.name,
              bodyNo: entry.bodyNo,
              passengers: entry.passengers,
              skips: entry.skips,
              isMe: entry.id == _driverId,
              quota: entry.quota,
              quotaCompletion: entry.quotaCompletion,
              arrivedAt: entry.arrivedAt,
              eligible: entry.eligible,
              activeShiftId: entry.activeShiftId,
            ),
        ];
        unawaited(_syncPendingPassengerEvents());
        if (phase == DriverPhase.inQueue &&
            !_line.any((entry) => entry.id == _driverId)) {
          phase = DriverPhase.idle;
        }
        if (!_disposed) notifyListeners();
      },
      onError: (Object error) {
        dataPersistenceError = 'Could not synchronize the shared queue: $error';
        if (!_disposed) notifyListeners();
      },
    );
    _firebaseDispatchSub = backend.watchCurrentDispatch().listen(
      (driverId) {
        _currentDispatchDriverId = driverId;
        if (!_disposed) notifyListeners();
      },
      onError: (Object error) {
        dataPersistenceError =
            'Could not synchronize the current dispatch: $error';
        if (!_disposed) notifyListeners();
      },
    );
    _watchActiveDriver();
    unawaited(_syncPendingPassengerEvents());
    _passengerSyncTimer ??= Timer.periodic(
      const Duration(seconds: 15),
      (_) => unawaited(_syncPendingPassengerEvents()),
    );
  }

  void _watchActiveDriver() {
    final backend = _firebaseBackend;
    final driverId = _driverId;
    if (backend == null || !backend.isReady || driverId.isEmpty) return;
    unawaited(_firebaseDriverSub?.cancel());
    _firebaseDriverSub = backend.watchDriver(driverId).listen(
      (data) {
        if (data == null || driverId != _driverId) return;
        if (data['activeShiftId'] == _activeShiftId && shiftActive) {
          final remotePassengers = data['passengers'] as int? ?? 0;
          final remoteQuota = data['dailyQuota'] as int? ?? quota;
          if (remotePassengers > shiftPassengers ||
              remoteQuota > quota) {
            shiftPassengers = remotePassengers > shiftPassengers
                ? remotePassengers
                : shiftPassengers;
            quota = remoteQuota > quota ? remoteQuota : quota;
            _persistCurrentDemoData();
            if (!_disposed) notifyListeners();
          }
        }
      },
      onError: (Object error) {
        dataPersistenceError =
            'Could not synchronize this driver’s shift: $error';
        if (!_disposed) notifyListeners();
      },
    );
  }

  Future<void> retryFirebaseConnection() async {
    final backend = _firebaseBackend;
    if (backend == null) {
      throw StateError('Firebase is not configured in this app instance.');
    }
    await backend.initialize();
    if (backend.isReady) {
      dataPersistenceError = null;
      _startFirebaseSubscriptions();
    } else {
      dataPersistenceError = backend.initializationError;
    }
    if (!_disposed) notifyListeners();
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

  Future<void> restoreDriverSession() async {
    final operation = ++_sessionOperation;
    _accountTransitioning = true;
    authLoading = true;
    authRestoreError = null;
    notifyListeners();
    try {
      await _authService.seedAccounts();
      final account = await _authService.restoreSession();
      final savedQueue = await _dataStore.loadSharedQueue();
      if (operation != _sessionOperation) return;
      _line = _deserializeQueue(savedQueue);
      if (account == null) {
        signedIn = false;
        _activeAccount = null;
        _driverId = '';
        driverName = '';
        driverBodyNo = '';
        _unloadDriverData();
        _setQueueOwnerFlags();
      } else {
        await _activateAccount(account);
      }
    } catch (error) {
      if (operation == _sessionOperation) {
        authRestoreError = 'Could not restore local demo data: $error';
      }
    } finally {
      if (operation == _sessionOperation) {
        authLoading = false;
        _accountTransitioning = false;
        if (!_disposed) notifyListeners();
      }
    }
  }

  Future<void> retryRestoreDriverSession() => restoreDriverSession();

  Future<void> signInAs(DemoAccount account) async {
    if (signedIn && _driverId == account.id) return;
    final operation = ++_sessionOperation;
    _accountTransitioning = true;
    authRestoreError = null;
    try {
      if (signedIn && _driverId != account.id) {
        await _saveCurrentDemoData();
        await _saveSharedQueue();
        await _button.disconnect();
        await _ledger.saveShiftState(active: false, shiftId: _activeShiftId);
        _scheduleTimer?.cancel();
        _scheduleTimer = null;
      }
      final selected = await _authService.signIn(account.id, account: account);
      _line = _deserializeQueue(await _dataStore.loadSharedQueue());
      await _activateAccount(selected);
      pendingEventBelongsToAnotherDriver = false;
      final pendingShiftId = pendingMismatchEvent?.shiftId;
      if (pendingShiftId != null) {
        final owner = await _dataStore.shiftOwner(pendingShiftId);
        pendingEventBelongsToAnotherDriver =
            owner != null && owner != _driverId;
      }
      notifyListeners();
    } finally {
      if (operation == _sessionOperation) {
        authLoading = false;
        _accountTransitioning = false;
        if (!_disposed) notifyListeners();
      }
    }
  }

  Future<void> signOut() async {
    final operation = ++_sessionOperation;
    _accountTransitioning = true;
    try {
      if (signedIn) {
        await _saveCurrentDemoData();
        await _saveSharedQueue();
        await _button.disconnect();
        await _ledger.saveShiftState(active: false, shiftId: _activeShiftId);
      }
      _scheduleTimer?.cancel();
      _scheduleTimer = null;
      await _authService.signOut();
      signedIn = false;
      _activeAccount = null;
      _driverId = '';
      driverName = '';
      driverBodyNo = '';
      _unloadDriverData();
      tabIndex = 0;
      notifyListeners();
    } finally {
      if (operation == _sessionOperation) {
        authLoading = false;
        _accountTransitioning = false;
        if (!_disposed) notifyListeners();
      }
    }
  }

  Future<void> _activateAccount(DemoAccount account) async {
    _activeAccount = account;
    _driverId = account.id;
    driverName = account.displayName;
    driverBodyNo = account.bodyNumber;
    final saved = await _dataStore.loadDriverState(account.id);
    _restoreDriverData(saved);
    _watchActiveDriver();
    _setQueueOwnerFlags();
    signedIn = true;
    tabIndex = 0;
    await _ledger.saveShiftState(
      active: shiftActive,
      shiftId: _activeShiftId,
    );
    if (_button.currentConnection == ButtonConnection.connected) {
      await _button.syncShift(
        active: shiftActive,
        shiftId: _activeShiftId ?? 0,
      );
      await _button.syncTrip(active: phase == DriverPhase.onTrip);
      await _button.syncShiftProgress(
          passengers: shiftPassengers, quota: quota);
    }
    if (shiftActive) _startScheduleTimer();
  }

  void _unloadDriverData() {
    _shift = null;
    _activeShiftId = null;
    quota = 0;
    shiftPassengers = 0;
    shiftTripCount = 0;
    _shiftStartedAt = null;
    _startedInsideWindow = false;
    phase = DriverPhase.idle;
    _tripStartedAt = null;
    tripPassengers = 0;
    summary = null;
    _trips = [];
    _shiftHistory.clear();
    _handledEventIds.clear();
    _lastButtonAt = null;
    _setQueueOwnerFlags();
  }

  void _startScheduleTimer() {
    _scheduleTimer?.cancel();
    _scheduleTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => checkScheduledEnd(),
    );
  }

  Map<String, dynamic> _serializeDriverData() => {
        'shift': _shift?.name,
        'activeShiftId': _activeShiftId,
        'quota': quota,
        'shiftPassengers': shiftPassengers,
        'shiftTripCount': shiftTripCount,
        'shiftStartedAt': _shiftStartedAt?.toIso8601String(),
        'startedInsideWindow': _startedInsideWindow,
        'phase': phase.name,
        'tripStartedAt': _tripStartedAt?.toIso8601String(),
        'tripPassengers': tripPassengers,
        'tripOrigin': _tripOrigin.name,
        'summary': _summaryToJson(summary),
        'trips': _trips.map(_tripToJson).toList(),
        'shiftHistory': _shiftHistory.map(_summaryToJson).toList(),
      };

  void _restoreDriverData(Map<String, dynamic>? saved) {
    _shift = _enumByName(Shift.values, saved?['shift'] as String?);
    _activeShiftId = saved?['activeShiftId'] as int?;
    quota = saved?['quota'] as int? ?? 0;
    shiftPassengers = saved?['shiftPassengers'] as int? ?? 0;
    shiftTripCount = saved?['shiftTripCount'] as int? ?? 0;
    _shiftStartedAt = _dateFromJson(saved?['shiftStartedAt']);
    _startedInsideWindow = saved?['startedInsideWindow'] as bool? ?? false;
    phase = _enumByName(DriverPhase.values, saved?['phase'] as String?) ??
        DriverPhase.idle;
    _tripStartedAt = _dateFromJson(saved?['tripStartedAt']);
    tripPassengers = saved?['tripPassengers'] as int? ?? 0;
    _tripOrigin =
        _enumByName(TripOrigin.values, saved?['tripOrigin'] as String?) ??
            TripOrigin.street;
    summary = _summaryFromJson(saved?['summary']);
    _trips = _tripListFromJson(saved?['trips']);
    _shiftHistory
      ..clear()
      ..addAll(_summaryListFromJson(saved?['shiftHistory']));
    if (!shiftActive) {
      _activeShiftId = null;
      quota = 0;
      phase = DriverPhase.idle;
      _tripStartedAt = null;
      tripPassengers = 0;
    } else if (phase == DriverPhase.inQueue &&
        !_line.any((entry) => entry.id == _myId)) {
      phase = DriverPhase.idle;
    }
    if (!shiftActive) {
      _scheduleTimer?.cancel();
      _scheduleTimer = null;
    }
  }

  void _persistCurrentDemoDataInBackground() {
    if (_driverId.isEmpty) return;
    unawaited(_dataStore
        .saveDriverState(
      _driverId,
      _serializeDriverData(),
    )
        .then((_) {
      dataPersistenceError = null;
    }).catchError((Object error) {
      dataPersistenceError = "Could not save this driver's local data: $error";
      if (!_disposed) notifyListeners();
    }));
  }

  void _persistCurrentDemoData() => _persistCurrentDemoDataInBackground();

  Future<void> _saveCurrentDemoData() async {
    if (_driverId.isEmpty) return;
    try {
      await _dataStore.saveDriverState(_driverId, _serializeDriverData());
      dataPersistenceError = null;
    } catch (error) {
      dataPersistenceError = "Could not save this driver's local data: $error";
      rethrow;
    }
  }

  void _saveSharedQueueInBackground() {
    unawaited(_saveSharedQueue().catchError((Object error) {
      dataPersistenceError = 'Could not save the shared queue: $error';
      if (!_disposed) notifyListeners();
    }));
  }

  Future<void> _saveSharedQueue() async {
    await _dataStore.saveSharedQueue(_line.map(_queueEntryToJson).toList());
    dataPersistenceError = null;
  }

  Map<String, dynamic> _queueEntryToJson(QueueEntry entry) => {
        'id': entry.id,
        'name': entry.name,
        'bodyNo': entry.bodyNo,
        'passengers': entry.passengers,
        'skips': entry.skips,
        'quota': entry.quota,
        'quotaCompletion': entry.quotaCompletion,
        'arrivalOrder': entry.arrivalOrder,
        'eligible': entry.eligible,
        'activeShiftId': entry.activeShiftId,
      };

  List<QueueEntry> _deserializeQueue(List<Map<String, dynamic>> values) => [
        for (final value in values)
          QueueEntry(
            id: value['id'] as String,
            name: value['name'] as String,
            bodyNo: value['bodyNo'] as String,
            passengers: value['passengers'] as int? ?? 0,
            skips: value['skips'] as int? ?? 0,
            isMe: value['id'] == _driverId,
            quota: value['quota'] as int? ?? 0,
            quotaCompletion:
                (value['quotaCompletion'] as num?)?.toDouble() ?? 0,
            arrivalOrder: value['arrivalOrder'] as int? ?? 0,
            eligible: value['eligible'] as bool? ?? true,
            activeShiftId: value['activeShiftId'] as int?,
          ),
      ];

  void _setQueueOwnerFlags() {
    _line = _deserializeQueue(_line.map(_queueEntryToJson).toList());
  }

  Map<String, dynamic> _tripToJson(TripRecord trip) => {
        'startedAt': trip.startedAt.toIso8601String(),
        'minutes': trip.minutes,
        'passengers': trip.passengers,
        'origin': trip.origin.name,
        'shift': trip.shift.name,
      };

  TripRecord _tripFromJson(Map<String, dynamic> json) => TripRecord(
        startedAt: DateTime.parse(json['startedAt'] as String),
        minutes: json['minutes'] as int,
        passengers: json['passengers'] as int,
        origin: _enumByName(TripOrigin.values, json['origin'] as String?) ??
            TripOrigin.street,
        shift: _enumByName(Shift.values, json['shift'] as String?) ?? Shift.am,
      );

  List<TripRecord> _tripListFromJson(Object? value) {
    if (value is! List) return [];
    return [
      for (final item in value)
        if (item is Map) _tripFromJson(Map<String, dynamic>.from(item)),
    ];
  }

  Map<String, dynamic>? _summaryToJson(ShiftSummary? value) {
    if (value == null) return null;
    return {
      'driverName': value.driverName,
      'bodyNo': value.bodyNo,
      'shift': value.shift.name,
      'quota': value.quota,
      'passengers': value.passengers,
      'trips': value.trips,
      'durationSeconds': value.duration.inSeconds,
      'reason': value.reason.name,
    };
  }

  ShiftSummary? _summaryFromJson(Object? value) {
    if (value is! Map) return null;
    final json = Map<String, dynamic>.from(value);
    return ShiftSummary(
      driverName: json['driverName'] as String,
      bodyNo: json['bodyNo'] as String,
      shift: _enumByName(Shift.values, json['shift'] as String?) ?? Shift.am,
      quota: json['quota'] as int,
      passengers: json['passengers'] as int,
      trips: json['trips'] as int,
      duration: Duration(seconds: json['durationSeconds'] as int),
      reason: _enumByName(ShiftEndReason.values, json['reason'] as String?) ??
          ShiftEndReason.manual,
    );
  }

  List<ShiftSummary> _summaryListFromJson(Object? value) {
    if (value is! List) return [];
    return [
      for (final item in value)
        if (item != null)
          if (_summaryFromJson(item) case final ShiftSummary summary) summary,
    ];
  }

  DateTime? _dateFromJson(Object? value) =>
      value is String ? DateTime.tryParse(value) : null;

  T? _enumByName<T extends Enum>(List<T> values, String? name) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return null;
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
  final List<ShiftSummary> _shiftHistory = [];
  List<ShiftSummary> get shiftHistory => List.unmodifiable(_shiftHistory);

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
    unawaited(_dataStore.saveShiftOwner(shiftId, _driverId).catchError(
      (Object error) {
        dataPersistenceError = 'Could not save local shift ownership: $error';
        if (!_disposed) notifyListeners();
      },
    ));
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
    _handledEventIds.clear();
    _lastButtonAt = null;
    _tripStartedAt = null;
    tripPassengers = 0;
    summary = null;
    tabIndex = 0;
    _startScheduleTimer();
    unawaited(_button.syncShiftProgress(
      passengers: shiftPassengers,
      quota: this.quota,
    ));
    _persistCurrentDemoData();
    unawaited(_firebaseBackend
        ?.startShift(
      driverId: _myId,
      shiftId: shiftId,
      shift: shift.name,
      quota: this.quota,
    )
        .catchError((Object error) {
      dataPersistenceError =
          'Shift started locally, but could not sync: $error';
      if (!_disposed) notifyListeners();
    }));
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
    _persistCurrentDemoData();
    unawaited(_firebaseBackend
        ?.raiseQuota(
      driverId: _myId,
      shiftId: _activeShiftId ?? 0,
      quota: quota,
    )
        .catchError((Object error) {
      dataPersistenceError = 'Quota raised locally, but could not sync: $error';
      if (!_disposed) notifyListeners();
    }));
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
    final endedShiftId = _activeShiftId;
    final endedPassengers = shiftPassengers;
    final endedQuota = quota;
    final endedTrips = shiftTripCount;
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
    _shiftHistory.insert(0, summary!);
    _clearShift();
    if (endedShiftId != null) {
      unawaited(_firebaseBackend
          ?.endShift(
        driverId: _myId,
        shiftId: endedShiftId,
        passengers: endedPassengers,
        quota: endedQuota,
        tripCount: endedTrips,
        reason: reason.name,
      )
          .catchError((Object error) {
        dataPersistenceError =
            'Shift ended locally, but could not sync: $error';
        if (!_disposed) notifyListeners();
      }));
    }
    _persistCurrentDemoData();
    notifyListeners();
  }

  /// Done on the shift summary screen.
  void dismissSummary() {
    summary = null;
    _persistCurrentDemoData();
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
    _line.removeWhere((entry) => entry.id == _myId);
    _saveSharedQueueInBackground();
    _tripStartedAt = null;
    tripPassengers = 0;
    _persistCurrentDemoData();
  }

  // ------------------------------------------------------------------ queue
  List<QueueEntry> _line = [];

  /// The terminal line in arrival order (includes the driver when in queue).
  List<QueueEntry> get line => List.unmodifiable(_line);

  String? get currentDispatchDriverId => _currentDispatchDriverId;

  /// The server-reserved driver, or the same deterministic local preview.
  QueueEntry? get nextInLine {
    final assignedId = _currentDispatchDriverId;
    if (assignedId != null) {
      for (final entry in _line) {
        if (entry.id == assignedId && entry.eligible && entry.isQuotaEligible) {
          return entry;
        }
      }
    }
    return pickNext(_line);
  }

  int? get myPosition => positionOf(_line, _myId);

  Future<String?> requestNextDispatch() async {
    if (dispatchInProgress) return _currentDispatchDriverId;
    final backend = _firebaseBackend;
    if (backend == null || !backend.isReady) {
      throw StateError(
        backend?.initializationError ?? 'Firebase is not connected.',
      );
    }
    dispatchInProgress = true;
    notifyListeners();
    try {
      final driverId = await backend.dispatchNext();
      _currentDispatchDriverId = driverId;
      dataPersistenceError = null;
      return driverId;
    } catch (error) {
      dataPersistenceError = 'Could not assign the next driver: $error';
      rethrow;
    } finally {
      dispatchInProgress = false;
      if (!_disposed) notifyListeners();
    }
  }

  String get _myId => _driverId;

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
    _saveSharedQueueInBackground();
    unawaited(_firebaseBackend
        ?.joinQueue(
      driverId: _myId,
      name: driverName,
      bodyNumber: driverBodyNo,
      quota: quota,
      passengers: shiftPassengers,
      activeShiftId: _activeShiftId,
    )
        .catchError((Object error) {
      dataPersistenceError =
          'Could not synchronize joining the shared queue: $error';
      if (!_disposed) notifyListeners();
    }));
    _persistCurrentDemoData();
    notifyListeners();
    return true;
  }

  void leaveQueue() {
    if (phase != DriverPhase.inQueue) return;
    _line.removeWhere((e) => e.id == _myId);
    phase = DriverPhase.idle;
    _saveSharedQueueInBackground();
    unawaited(_firebaseBackend?.leaveQueue(_myId).catchError((Object error) {
      dataPersistenceError =
          'Could not synchronize leaving the shared queue: $error';
      if (!_disposed) notifyListeners();
    }));
    _persistCurrentDemoData();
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
    _saveSharedQueueInBackground();
    unawaited(_firebaseBackend?.setBreak(_myId, onBreak).catchError(
      (Object error) {
        dataPersistenceError = 'Could not synchronize break status: $error';
        if (!_disposed) notifyListeners();
      },
    ));
    _persistCurrentDemoData();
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
  bool _accountTransitioning = false;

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
      if (phase == DriverPhase.inQueue) {
        dispatch(_line, _myId);
        unawaited(
            _firebaseBackend?.leaveQueue(_myId).catchError((Object error) {
          dataPersistenceError = 'Could not synchronize trip departure: $error';
          if (!_disposed) notifyListeners();
        }));
      }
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
    final stableEventId = eventId ??
        'app_${_activeShiftId}_${_now().microsecondsSinceEpoch}_${shiftPassengers}';
    unawaited(_firebaseBackend
        ?.recordPassengerEvent(
      eventId: stableEventId,
      driverId: _myId,
      shiftId: _activeShiftId ?? 0,
      passengers: shiftPassengers,
      quota: quota,
    )
        .catchError((Object error) {
      dataPersistenceError =
          'Passenger recorded locally, but could not sync: $error';
      if (!_disposed) notifyListeners();
    }));
    _persistCurrentDemoData();
    if (phase != DriverPhase.inQueue) _saveSharedQueueInBackground();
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
    if (_activeShiftId != null) {
      unawaited(_firebaseBackend
          ?.recordTrip(
        tripId: 'trip_${_activeShiftId}_${started.microsecondsSinceEpoch}',
        driverId: _myId,
        shiftId: _activeShiftId!,
        passengers: tripPassengers,
        origin: _tripOrigin.name,
        shift: shift.name,
      )
          .catchError((Object error) {
        dataPersistenceError = 'Trip saved locally, but could not sync: $error';
        if (!_disposed) notifyListeners();
      }));
    }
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
      _persistCurrentDemoData();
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
      pendingEventBelongsToAnotherDriver = false;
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
    final oldShiftId = pendingMismatchEvent!.shiftId;
    if (oldShiftId != null) {
      final owner = await _dataStore.shiftOwner(oldShiftId);
      if (owner != null && owner != _driverId) {
        pendingEventBelongsToAnotherDriver = true;
        throw StateError(
          'These saved presses belong to another demo driver and cannot be '
          'reassigned. Discard them or switch back to that driver.',
        );
      }
    }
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
      pendingEventBelongsToAnotherDriver = false;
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
    if (_accountTransitioning) {
      pendingMismatchEvent = event;
      pendingShiftMismatch = true;
      notifyListeners();
      return;
    }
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
    final receivedDriverId = _driverId;
    if (event.shiftId != null) {
      final String? owner;
      try {
        owner = await _dataStore.shiftOwner(event.shiftId!);
      } catch (error) {
        dataPersistenceError = 'Could not verify saved press ownership: $error';
        notifyListeners();
        return;
      }
      if (owner != null && owner != receivedDriverId) {
        pendingShiftMismatch = true;
        pendingMismatchEvent = event;
        pendingEventBelongsToAnotherDriver = true;
        notifyListeners();
        return;
      }
    }
    if (event.shiftId == null &&
        event.deviceId != null &&
        event.sequence != null) {
      pendingShiftMismatch = true;
      pendingMismatchEvent = event;
      pendingEventBelongsToAnotherDriver = false;
      notifyListeners();
      return;
    }
    if (receivedDriverId != _driverId || _accountTransitioning) {
      pendingShiftMismatch = true;
      pendingMismatchEvent = event;
      notifyListeners();
      return;
    }
    if (event.shiftId != null && event.shiftId != activeShiftId) {
      if (pendingMismatchResolutionInProgress) return;
      pendingShiftMismatch = true;
      pendingMismatchEvent = event;
      pendingEventBelongsToAnotherDriver = false;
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
    } catch (error) {
      dataPersistenceError =
          'Could not check the saved passenger event: $error';
      notifyListeners();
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
      } catch (error) {
        dataPersistenceError =
            'Could not save the passenger event receipt: $error';
        notifyListeners();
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
      try {
        await _saveCurrentDemoData();
        await _saveSharedQueue();
      } catch (error) {
        dataPersistenceError = 'Could not save passenger event: $error';
        notifyListeners();
        return;
      }
      pendingShiftMismatch = false;
      pendingMismatchEvent = null;
      pendingEventBelongsToAnotherDriver = false;
      await _button.acknowledge(key);
      notifyListeners();
    }
  }

  // ------------------------------------------------------------ demo tools
  /// Demo: the Bluetooth link drops, then returns after a few seconds.
  void simulateConnectionLoss() {
    final service = _button;
    if (service is SimulatedButtonService) service.dropConnection();
  }

  Future<DemoAccount> addDummyDriver({
    required String name,
    required String bodyNumber,
    required int dailyQuota,
  }) async {
    final backend = _firebaseBackend;
    if (backend == null || !backend.isReady) {
      throw StateError(
          'Firebase is not configured. No dummy account was added.');
    }
    return backend.addDummyDriver(
      name: name,
      bodyNumber: bodyNumber,
      dailyQuota: dailyQuota,
    );
  }

  Future<List<DemoAccount>> getDummyDrivers() async {
    final backend = _firebaseBackend;
    if (backend == null || !backend.isReady) return const [];
    return backend.getDummyDrivers();
  }

  Future<void> removeDummyDriver(String driverId) async {
    final backend = _firebaseBackend;
    if (backend == null || !backend.isReady) {
      throw StateError('Firebase is not configured.');
    }
    await backend.removeDummyDriver(driverId);
  }

  Future<void> seedDemoAccounts() async {
    final backend = _firebaseBackend;
    if (backend == null || !backend.isReady) {
      throw StateError('Firebase is not configured.');
    }
    await backend.seedAccounts();
  }

  Future<void> resetSharedQueue() async {
    final backend = _firebaseBackend;
    if (backend == null || !backend.isReady) {
      throw StateError('Firebase is not configured.');
    }
    await backend.resetQueue();
  }

  /// Clears every local demo driver's history and the shared queue.
  Future<void> resetDemo() async {
    await signOut();
    await _dataStore.clearDriverAndQueueData();
    await _firebaseBackend?.resetQueue();
    _line.clear();
    tabIndex = 0;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _scheduleTimer?.cancel();
    _passengerSyncTimer?.cancel();
    unawaited(_firebaseAccountSub?.cancel());
    unawaited(_firebaseQueueSub?.cancel());
    unawaited(_firebaseDispatchSub?.cancel());
    unawaited(_firebaseDriverSub?.cancel());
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
