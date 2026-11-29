import 'package:sqflite/sqflite.dart';

abstract class EventLedger {
  Future<bool> hasEvent(String key);
  Future<bool> recordEvent({
    required String key,
    required int deviceId,
    required int sequence,
    required int shiftId,
  });
  Future<int?> loadActiveShiftId();
  Future<bool> loadShiftActive();
  Future<void> saveShiftState({required bool active, required int? shiftId});
}

class MemoryEventLedger implements EventLedger {
  final Set<String> _events = {};
  int? _shiftId;
  bool _active = false;

  @override
  Future<bool> hasEvent(String key) async => _events.contains(key);

  @override
  Future<bool> recordEvent({
    required String key,
    required int deviceId,
    required int sequence,
    required int shiftId,
  }) async {
    if (_events.contains(key)) return false;
    _events.add(key);
    return true;
  }

  @override
  Future<int?> loadActiveShiftId() async => _shiftId;

  @override
  Future<bool> loadShiftActive() async => _active;

  @override
  Future<void> saveShiftState({required bool active, required int? shiftId}) async {
    _active = active;
    _shiftId = shiftId;
  }
}

class SqliteEventLedger implements EventLedger {
  Database? _db;

  Future<Database> get database async {
    final existing = _db;
    if (existing != null) return existing;
    final db = await openDatabase(
      'passago_event_ledger.db',
      version: 1,
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE events (key TEXT PRIMARY KEY, device_id INTEGER NOT NULL, sequence INTEGER NOT NULL, shift_id INTEGER NOT NULL, recorded_at INTEGER NOT NULL)',
        );
        await db.execute(
          'CREATE TABLE shift_state (id INTEGER PRIMARY KEY CHECK (id = 1), active INTEGER NOT NULL, shift_id INTEGER)',
        );
        await db.insert('shift_state', {'id': 1, 'active': 0, 'shift_id': null});
      },
    );
    _db = db;
    return db;
  }

  @override
  Future<bool> hasEvent(String key) async {
    final db = await database;
    final rows = await db.query('events', where: 'key = ?', whereArgs: [key], limit: 1);
    return rows.isNotEmpty;
  }

  @override
  Future<bool> recordEvent({
    required String key,
    required int deviceId,
    required int sequence,
    required int shiftId,
  }) async {
    final db = await database;
    return db.transaction((txn) async {
      final existing = await txn.query(
        'events',
        where: 'key = ?',
        whereArgs: [key],
        limit: 1,
      );
      if (existing.isNotEmpty) return false;
      await txn.insert('events', {
        'key': key,
        'device_id': deviceId,
        'sequence': sequence,
        'shift_id': shiftId,
        'recorded_at': DateTime.now().millisecondsSinceEpoch,
      });
      return true;
    });
  }

  @override
  Future<int?> loadActiveShiftId() async {
    final db = await database;
    final rows = await db.query('shift_state', where: 'id = 1');
    if (rows.isEmpty) return null;
    return rows.first['shift_id'] as int?;
  }

  @override
  Future<bool> loadShiftActive() async {
    final db = await database;
    final rows = await db.query('shift_state', where: 'id = 1');
    if (rows.isEmpty) return false;
    return (rows.first['active'] as int) == 1;
  }

  @override
  Future<void> saveShiftState({required bool active, required int? shiftId}) async {
    final db = await database;
    await db.update(
      'shift_state',
      {'active': active ? 1 : 0, 'shift_id': shiftId},
      where: 'id = 1',
    );
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
