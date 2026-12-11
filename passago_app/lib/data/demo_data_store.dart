import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class DemoDataStore {
  static const _queueKey = 'passago_demo_shared_queue_v1';
  static const _shiftOwnersKey = 'passago_demo_shift_owners_v1';
  static const _driverPrefix = 'passago_demo_driver_state_v1_';
  static const _passengerOutboxKey = 'passago_pending_passenger_sync_v1';

  Future<void> _writeTail = Future<void>.value();
  final Map<String, String> _shiftOwners = {};

  Future<Map<String, dynamic>?> loadDriverState(String driverId) async {
    await _writeTail;
    final preferences = await SharedPreferences.getInstance();
    final value = preferences.getString('$_driverPrefix$driverId');
    if (value == null) return null;
    return _decodeMap(value, 'driver $driverId');
  }

  Future<void> saveDriverState(
    String driverId,
    Map<String, dynamic> state,
  ) {
    return _enqueueWrite(() async {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setString(
        '$_driverPrefix$driverId',
        jsonEncode(state),
      );
      if (!saved) throw StateError('Could not save local driver data.');
    });
  }

  Future<List<Map<String, dynamic>>> loadSharedQueue() async {
    await _writeTail;
    final preferences = await SharedPreferences.getInstance();
    final value = preferences.getString(_queueKey);
    if (value == null) return [];
    final decoded = jsonDecode(value);
    if (decoded is! List) {
      throw const FormatException('Saved shared queue has an invalid format.');
    }
    return [
      for (final item in decoded)
        if (item is Map) Map<String, dynamic>.from(item),
    ];
  }

  Future<void> saveSharedQueue(List<Map<String, dynamic>> queue) {
    return _enqueueWrite(() async {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setString(_queueKey, jsonEncode(queue));
      if (!saved) throw StateError('Could not save the shared demo queue.');
    });
  }

  Future<void> enqueuePassengerSync(Map<String, dynamic> event) {
    return _enqueueWrite(() async {
      final preferences = await SharedPreferences.getInstance();
      final pending = await _loadPassengerOutbox(preferences);
      final eventId = event['eventId'];
      if (eventId is! String || eventId.isEmpty) {
        throw ArgumentError.value(eventId, 'eventId', 'Must be non-empty.');
      }
      if (!pending.any((item) => item['eventId'] == eventId)) {
        pending.add(Map<String, dynamic>.from(event));
      }
      final saved = await preferences.setString(
        _passengerOutboxKey,
        jsonEncode(pending),
      );
      if (!saved) throw StateError('Could not save pending passenger sync.');
    });
  }

  Future<List<Map<String, dynamic>>> loadPendingPassengerSyncs() async {
    await _writeTail;
    final preferences = await SharedPreferences.getInstance();
    return _loadPassengerOutbox(preferences);
  }

  Future<void> removePendingPassengerSync(String eventId) {
    return _enqueueWrite(() async {
      final preferences = await SharedPreferences.getInstance();
      final pending = await _loadPassengerOutbox(preferences)
        ..removeWhere((item) => item['eventId'] == eventId);
      final saved = await preferences.setString(
        _passengerOutboxKey,
        jsonEncode(pending),
      );
      if (!saved) throw StateError('Could not remove synced passenger event.');
    });
  }

  Future<void> saveShiftOwner(int shiftId, String driverId) {
    _shiftOwners['$shiftId'] = driverId;
    return _enqueueWrite(() async {
      final preferences = await SharedPreferences.getInstance();
      final owners = _decodeOwners(preferences.getString(_shiftOwnersKey));
      owners.addAll(_shiftOwners);
      final saved = await preferences.setString(
        _shiftOwnersKey,
        jsonEncode(owners),
      );
      if (!saved) throw StateError('Could not save local shift ownership.');
    });
  }

  Future<String?> shiftOwner(int shiftId) async {
    await _writeTail;
    final cached = _shiftOwners['$shiftId'];
    if (cached != null) return cached;
    final preferences = await SharedPreferences.getInstance();
    final owners = _decodeOwners(preferences.getString(_shiftOwnersKey));
    _shiftOwners.addAll(owners);
    return _shiftOwners['$shiftId'];
  }

  Future<void> clearDriverAndQueueData() {
    return _enqueueWrite(() async {
      final preferences = await SharedPreferences.getInstance();
      for (final account in const [
        'driver_01',
        'driver_02',
        'driver_03',
        'driver_04',
        'driver_05',
        'driver_06',
      ]) {
        await preferences.remove('$_driverPrefix$account');
      }

      Future<List<Map<String, dynamic>>> _loadPassengerOutbox(
        SharedPreferences preferences,
      ) async {
        final value = preferences.getString(_passengerOutboxKey);
        if (value == null) return [];
        final decoded = jsonDecode(value);
        if (decoded is! List) {
          throw const FormatException(
            'Pending passenger sync data has an invalid format.',
          );
        }
        return [
          for (final item in decoded)
            if (item is Map) Map<String, dynamic>.from(item),
        ];
      }
      await preferences.remove(_queueKey);
      await preferences.remove(_shiftOwnersKey);
      _shiftOwners.clear();
    });
  }

  Future<void> _enqueueWrite(Future<void> Function() write) {
    final operation = _writeTail.then((_) => write());
    _writeTail = operation.catchError((Object _) {});
    return operation;
  }

  Map<String, dynamic> _decodeMap(String value, String label) {
    final decoded = jsonDecode(value);
    if (decoded is! Map) {
      throw FormatException('Saved $label data has an invalid format.');
    }
    return Map<String, dynamic>.from(decoded);
  }

  Map<String, String> _decodeOwners(String? value) {
    if (value == null) return {};
    final decoded = jsonDecode(value);
    if (decoded is! Map) {
      throw const FormatException(
          'Saved shift ownership has an invalid format.');
    }
    return decoded.map(
      (key, owner) => MapEntry(key.toString(), owner as String),
    );
  }
}
