import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../logic/queue_logic.dart';
import '../models.dart';
import 'demo_auth_service.dart';

class FirebaseBackend {
  FirebaseBackend({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth,
        _firestore = firestore;

  FirebaseAuth? _auth;
  FirebaseFirestore? _firestore;
  String? initializationError;
  bool get isReady => initializationError == null && _firestore != null;

  static const terminalId = 'demo_terminal_01';

  Future<void> initialize() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _auth ??= FirebaseAuth.instance;
      _firestore ??= FirebaseFirestore.instance;
      if (_auth!.currentUser == null) {
        await _auth!.signInAnonymously();
      }
      await seedAccounts();
      await _ensureTerminal();
      initializationError = null;
    } catch (error) {
      initializationError = 'Could not connect to Firebase: $error';
    }
  }

  Future<void> _ensureTerminal() async {
    final ref = _firestore!.collection('terminals').doc(terminalId);
    await _firestore!.runTransaction<void>((txn) async {
      final snapshot = await txn.get(ref);
      if (!snapshot.exists) {
        txn.set(ref, {
          'terminalId': terminalId,
          'name': 'Demo Terminal',
          'demo': true,
          'queueOrder': <String>[],
          'nextArrivalOrder': 1,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        final data = snapshot.data()!;
        final updates = <String, Object>{};
        if (data['queueOrder'] is! List) updates['queueOrder'] = <String>[];
        if (data['nextArrivalOrder'] is! int) {
          updates['nextArrivalOrder'] = 1;
        }
        if (data['dispatchCount'] is! int) updates['dispatchCount'] = 0;
        if (updates.isNotEmpty) {
          updates['updatedAt'] = FieldValue.serverTimestamp();
          txn.update(ref, updates);
        }
      }
    });
  }

  Future<void> seedAccounts() async {
    final firestore = _firestore;
    if (firestore == null) return;
    final batch = firestore.batch();
    var hasWrites = false;
    for (final account in DemoAuthService.accounts) {
      final ref = firestore.collection('drivers').doc(account.id);
      final snapshot = await ref.get();
      if (snapshot.exists) continue;
      batch.set(ref, {
        'id': account.id,
        'name': account.displayName,
        'bodyNumber': account.bodyNumber,
        'dailyQuota': account.dailyQuota,
        'passengers': 0,
        'quotaCompletion': 0.0,
        'shiftStatus': 'idle',
        'queueStatus': 'idle',
        'isDemo': true,
        'isPredefined': true,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      hasWrites = true;
    }
    if (hasWrites) await batch.commit();
  }

  Stream<List<DemoAccount>> watchAccounts() {
    final firestore = _firestore;
    if (firestore == null) return const Stream.empty();
    return firestore.collection('drivers').snapshots().map((snapshot) {
      final accounts = snapshot.docs.map((doc) {
        final data = doc.data();
        return DemoAccount(
          id: doc.id,
          displayName: (data['name'] as String?) ?? doc.id,
          bodyNumber: (data['bodyNumber'] as String?) ?? 'N/A',
          dailyQuota: data['dailyQuota'] as int? ?? 0,
          isDemo: data['isDemo'] as bool? ?? true,
        );
      }).toList();
      accounts.sort((a, b) {
        if (a.id.startsWith('driver_') && !b.id.startsWith('driver_'))
          return -1;
        if (!a.id.startsWith('driver_') && b.id.startsWith('driver_')) return 1;
        return a.displayName.compareTo(b.displayName);
      });
      return accounts;
    });
  }

  Stream<Map<String, dynamic>?> watchDriver(String driverId) {
    final firestore = _firestore;
    if (firestore == null) return const Stream.empty();
    return firestore
        .collection('drivers')
        .doc(driverId)
        .snapshots()
        .map((snapshot) => snapshot.data());
  }

  Stream<List<QueueEntry>> watchQueue() {
    final firestore = _firestore;
    if (firestore == null) return const Stream.empty();
    return firestore
        .collection('terminals')
        .doc(terminalId)
        .collection('queue')
        .orderBy('arrivalOrder')
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) {
              final data = doc.data();
              final arrivedAt = data['arrivedAt'] as Timestamp?;
              return QueueEntry(
                id: doc.id,
                name: (data['name'] as String?) ?? doc.id,
                bodyNo: (data['bodyNumber'] as String?) ?? 'N/A',
                passengers: data['passengers'] as int? ?? 0,
                skips: data['skips'] as int? ?? 0,
                quota: data['quota'] as int? ?? 0,
                quotaCompletion:
                    (data['quotaCompletion'] as num?)?.toDouble() ?? 0,
                arrivedAt: arrivedAt?.toDate(),
                arrivalOrder: data['arrivalOrder'] as int? ?? 0,
                eligible: data['eligible'] as bool? ?? true,
                activeShiftId: data['activeShiftId'] as int?,
              );
            }).toList());
  }

  Stream<String?> watchCurrentDispatch() {
    final firestore = _firestore;
    if (firestore == null) return const Stream.empty();
    return firestore
        .collection('terminals')
        .doc(terminalId)
        .snapshots()
        .map((snapshot) {
      final dispatch = snapshot.data()?['currentDispatch'];
      return dispatch is Map ? dispatch['driverId'] as String? : null;
    });
  }

  Future<DemoAccount> addDummyDriver({
    required String name,
    required String bodyNumber,
    required int dailyQuota,
  }) async {
    final firestore = _requireFirestore();
    final suffix =
        '${DateTime.now().millisecondsSinceEpoch}_${Random.secure().nextInt(1 << 32)}';
    final id = 'dummy_${suffix.hashCode.abs()}';
    await firestore.collection('drivers').doc(id).set({
      'id': id,
      'name': name.trim(),
      'bodyNumber': bodyNumber.trim(),
      'dailyQuota': dailyQuota,
      'passengers': 0,
      'quotaCompletion': 0.0,
      'shiftStatus': 'idle',
      'queueStatus': 'idle',
      'isDemo': true,
      'isPredefined': false,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return DemoAccount(
      id: id,
      displayName: name.trim(),
      bodyNumber: bodyNumber.trim(),
      dailyQuota: dailyQuota,
      isDemo: true,
    );
  }

  Future<List<DemoAccount>> getDummyDrivers() async {
    final firestore = _requireFirestore();
    final snapshot = await firestore
        .collection('drivers')
        .where('isPredefined', isEqualTo: false)
        .get();
    return snapshot.docs.map((doc) {
      final data = doc.data();
      return DemoAccount(
        id: doc.id,
        displayName: (data['name'] as String?) ?? doc.id,
        bodyNumber: (data['bodyNumber'] as String?) ?? 'N/A',
        dailyQuota: data['dailyQuota'] as int? ?? 0,
        isDemo: true,
      );
    }).toList();
  }

  Future<void> removeDummyDriver(String driverId) async {
    final firestore = _requireFirestore();
    final transaction = firestore.runTransaction<void>((txn) async {
      final driverRef = firestore.collection('drivers').doc(driverId);
      final queueRef = firestore
          .collection('terminals')
          .doc(terminalId)
          .collection('queue')
          .doc(driverId);
      final [driverSnapshot, queueSnapshot] = await Future.wait([
        txn.get(driverRef),
        txn.get(queueRef),
      ]);
      final data = driverSnapshot.data();
      if (data == null || data['isPredefined'] == true) {
        throw StateError('Only dummy demo drivers can be removed.');
      }
      if (queueSnapshot.exists ||
          data['activeTrip'] == true ||
          data['hasPendingPassengerEvents'] == true) {
        throw StateError(
          'This dummy driver has active queue or passenger event records.',
        );
      }
      txn.delete(driverRef);
    });
    await transaction;
  }

  Future<void> joinQueue({
    required String driverId,
    required String name,
    required String bodyNumber,
    required int quota,
    required int passengers,
    required int? activeShiftId,
  }) async {
    final firestore = _requireFirestore();
    final terminalRef = firestore.collection('terminals').doc(terminalId);
    final driverRef = firestore.collection('drivers').doc(driverId);
    final queueRef = terminalRef.collection('queue').doc(driverId);
    await firestore.runTransaction<void>((txn) async {
      final terminalSnapshot = await txn.get(terminalRef);
      final driverSnapshot = await txn.get(driverRef);
      final snapshot = await txn.get(queueRef);
      if (snapshot.exists) return;
      final terminal = terminalSnapshot.data();
      final driver = driverSnapshot.data();
      if (terminal == null || driver == null) {
        throw StateError('The terminal or driver profile is missing.');
      }
      final storedShiftId = driver['activeShiftId'] as int?;
      final storedPassengers = driver['passengers'] as int? ?? 0;
      final storedQuota = driver['dailyQuota'] as int? ?? quota;
      if (driver['shiftStatus'] != 'active' ||
          storedShiftId != activeShiftId ||
          storedPassengers >= storedQuota) {
        throw StateError(
          'This driver is not eligible to join the terminal queue.',
        );
      }
      final ids = _queueIds(terminal);
      if (ids.contains(driverId)) return;
      final nextOrder = terminal['nextArrivalOrder'] as int? ?? 1;
      txn.set(queueRef, {
        'driverId': driverId,
        'name': name,
        'bodyNumber': bodyNumber,
        'passengers': passengers,
        'quota': quota,
        'quotaCompletion': quota <= 0 ? 0.0 : passengers / quota,
        'skips': 0,
        'eligible': true,
        'activeShiftId': activeShiftId,
        'arrivalOrder': nextOrder,
        'arrivedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      txn.update(terminalRef, {
        'queueOrder': [...ids, driverId],
        'nextArrivalOrder': nextOrder + 1,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      txn.update(driverRef, {
        'queueStatus': 'inQueue',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> leaveQueue(String driverId) async {
    final firestore = _requireFirestore();
    final terminalRef = firestore.collection('terminals').doc(terminalId);
    final driverRef = firestore.collection('drivers').doc(driverId);
    final queueRef = terminalRef.collection('queue').doc(driverId);
    await firestore.runTransaction<void>((txn) async {
      final terminalSnapshot = await txn.get(terminalRef);
      final driverSnapshot = await txn.get(driverRef);
      final queueSnapshot = await txn.get(queueRef);
      final terminal = terminalSnapshot.data();
      if (terminal == null) return;
      final ids = _queueIds(terminal)..remove(driverId);
      final updates = <String, Object>{
        'queueOrder': ids,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      final dispatch = terminal['currentDispatch'];
      if (dispatch is Map && dispatch['driverId'] == driverId) {
        updates['currentDispatch'] = FieldValue.delete();
      }
      txn.update(terminalRef, updates);
      if (queueSnapshot.exists) txn.delete(queueRef);
      if (driverSnapshot.exists) {
        txn.update(driverRef, {
          'queueStatus': 'idle',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  Future<void> setBreak(String driverId, bool onBreak) async {
    final firestore = _requireFirestore();
    final terminalRef = firestore.collection('terminals').doc(terminalId);
    final driverRef = firestore.collection('drivers').doc(driverId);
    final queueRef = terminalRef.collection('queue').doc(driverId);
    await firestore.runTransaction<void>((txn) async {
      final terminalSnapshot = await txn.get(terminalRef);
      final driverSnapshot = await txn.get(driverRef);
      final queueSnapshot = await txn.get(queueRef);
      final terminal = terminalSnapshot.data();
      if (terminal != null) {
        final ids = _queueIds(terminal);
        final updates = <String, Object>{
          'updatedAt': FieldValue.serverTimestamp(),
        };
        if (onBreak) {
          ids.remove(driverId);
          updates['queueOrder'] = ids;
          final dispatch = terminal['currentDispatch'];
          if (dispatch is Map && dispatch['driverId'] == driverId) {
            updates['currentDispatch'] = FieldValue.delete();
          }
        }
        txn.update(terminalRef, updates);
      }
      if (onBreak && queueSnapshot.exists) txn.delete(queueRef);
      if (driverSnapshot.exists) {
        txn.update(driverRef, {
          'queueStatus': onBreak ? 'break' : 'idle',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  Future<void> recordPassengerEvent({
    required String eventId,
    required String driverId,
    required int shiftId,
    required int passengers,
    required int quota,
  }) async {
    final firestore = _requireFirestore();
    await firestore.runTransaction<void>((txn) async {
      final eventRef = firestore.collection('passenger_events').doc(eventId);
      final eventSnapshot = await txn.get(eventRef);
      if (eventSnapshot.exists) return;

      final driverRef = firestore.collection('drivers').doc(driverId);
      final terminalRef = firestore.collection('terminals').doc(terminalId);
      final shiftRef = firestore.collection('shifts').doc('$shiftId');
      final driverSnapshot = await txn.get(driverRef);
      final shiftSnapshot = await txn.get(shiftRef);
      final terminalSnapshot = await txn.get(terminalRef);
      final terminal = terminalSnapshot.data();
      final queueIds = terminal == null ? <String>[] : _queueIds(terminal);
      final queue = terminalRef.collection('queue');
      final queueSnapshots = await Future.wait(
        queueIds.map((id) => txn.get(queue.doc(id))).toList(),
      );
      final queueById = <String, DocumentSnapshot<Map<String, dynamic>>>{
        for (var index = 0; index < queueIds.length; index++)
          queueIds[index]: queueSnapshots[index],
      };
      final driver = driverSnapshot.data() ?? <String, dynamic>{};
      final shiftData = shiftSnapshot.data();
      if (shiftData != null &&
          shiftData['driverId'] != null &&
          shiftData['driverId'] != driverId) {
        throw StateError('Passenger event shift ownership does not match.');
      }
      if (driver['activeShiftId'] != null &&
          driver['activeShiftId'] != shiftId) {
        throw StateError('Passenger event belongs to a different active shift.');
      }

      final total = (shiftData?['passengers'] as int? ?? 0) + 1;
      final currentQuota =
          shiftData?['quota'] as int? ?? driver['dailyQuota'] as int? ?? quota;
      final completion =
          currentQuota <= 0 ? 0.0 : total / currentQuota;
      final index = queueIds.indexOf(driverId);
      final updatedQueueIds = List<String>.from(queueIds);
      final currentDispatch = terminal?['currentDispatch'];
      final clearsDispatch =
          currentDispatch is Map && currentDispatch['driverId'] == driverId;

      if (index >= 0) {
        for (var i = 0; i < index; i++) {
          final ahead = queueSnapshots[i].data();
          if (ahead == null) continue;
          final aheadEntry = _queueEntryFromData(queueIds[i], ahead);
          if (aheadEntry.eligible &&
              aheadEntry.isQuotaEligible &&
              aheadEntry.skips < maxSkips) {
            txn.update(queue.doc(queueIds[i]), {
              'skips': aheadEntry.skips + 1,
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }
        }
        updatedQueueIds.removeAt(index);
        txn.delete(queue.doc(driverId));
      }

      txn.set(eventRef, {
        'eventId': eventId,
        'driverId': driverId,
        'shiftId': shiftId,
        'localPassengerCount': passengers,
        'dailyQuotaAtCapture': quota,
        'recordedAt': FieldValue.serverTimestamp(),
        'synced': true,
      });
      txn.set(
        driverRef,
        {
          'activeShiftId': shiftId,
          'shiftStatus': 'active',
          'queueStatus': currentQuota > 0 && total >= currentQuota
              ? 'quotaReached'
              : 'onTrip',
          'dailyQuota': currentQuota,
          'passengers': total,
          'quotaCompletion': completion,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      txn.set(
        shiftRef,
        {
          'id': shiftId,
          'driverId': driverId,
          'passengers': total,
          'quota': currentQuota,
          'quotaCompletion': completion,
          'updatedAt': FieldValue.serverTimestamp(),
          if (shiftData == null) 'startedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      if (terminal != null && (index >= 0 || clearsDispatch)) {
        final terminalUpdates = <String, Object>{
          'queueOrder': updatedQueueIds,
          'updatedAt': FieldValue.serverTimestamp(),
        };
        if (clearsDispatch) {
          terminalUpdates['currentDispatch'] = FieldValue.delete();
        }
        txn.update(terminalRef, terminalUpdates);
      }
    });
  }

  Future<void> startShift({
    required String driverId,
    required int shiftId,
    required String shift,
    required int quota,
  }) async {
    final firestore = _requireFirestore();
    final terminalRef = firestore.collection('terminals').doc(terminalId);
    final driverRef = firestore.collection('drivers').doc(driverId);
    final queueRef = terminalRef.collection('queue').doc(driverId);
    final shiftRef = firestore.collection('shifts').doc('$shiftId');
    await firestore.runTransaction<void>((txn) async {
      final terminalSnapshot = await txn.get(terminalRef);
      final driverSnapshot = await txn.get(driverRef);
      final queueSnapshot = await txn.get(queueRef);
      final terminal = terminalSnapshot.data();
      if (terminal == null) {
        throw StateError('The demonstration terminal has not been initialized.');
      }
      final ids = _queueIds(terminal)..remove(driverId);
      final terminalUpdates = <String, Object>{
        'queueOrder': ids,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      final dispatch = terminal['currentDispatch'];
      if (dispatch is Map && dispatch['driverId'] == driverId) {
        terminalUpdates['currentDispatch'] = FieldValue.delete();
      }
      txn.update(terminalRef, terminalUpdates);
      if (queueSnapshot.exists) txn.delete(queueRef);
      if (driverSnapshot.exists) {
        txn.update(driverRef, {
        'shiftStatus': 'active',
        'activeShiftId': shiftId,
        'shift': shift,
        'dailyQuota': quota,
        'passengers': 0,
        'quotaCompletion': 0.0,
        'queueStatus': 'idle',
        'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        txn.set(driverRef, {
          'id': driverId,
          'shiftStatus': 'active',
          'activeShiftId': shiftId,
          'shift': shift,
          'dailyQuota': quota,
          'passengers': 0,
          'quotaCompletion': 0.0,
          'queueStatus': 'idle',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      txn.set(shiftRef, {
      'id': shiftId,
      'driverId': driverId,
      'shift': shift,
      'quota': quota,
      'passengers': 0,
      'tripCount': 0,
      'status': 'active',
      'startedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    });
  }

  Future<void> raiseQuota({
    required String driverId,
    required int shiftId,
    required int quota,
  }) async {
    final firestore = _requireFirestore();
    final batch = firestore.batch();
    batch.set(
      firestore.collection('drivers').doc(driverId),
      {
        'dailyQuota': quota,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    batch.set(
      firestore.collection('shifts').doc('$shiftId'),
      {'quota': quota, 'updatedAt': FieldValue.serverTimestamp()},
      SetOptions(merge: true),
    );
    await batch.commit();
  }

  Future<void> recordTrip({
    required String tripId,
    required String driverId,
    required int shiftId,
    required int passengers,
    required String origin,
    required String shift,
  }) async {
    final firestore = _requireFirestore();
    await firestore.collection('trips').doc(tripId).set({
      'id': tripId,
      'driverId': driverId,
      'shiftId': shiftId,
      'passengers': passengers,
      'origin': origin,
      'shift': shift,
      'startedAt': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> endShift({
    required String driverId,
    required int shiftId,
    required int passengers,
    required int quota,
    required int tripCount,
    required String reason,
  }) async {
    final firestore = _requireFirestore();
    final terminalRef = firestore.collection('terminals').doc(terminalId);
    final driverRef = firestore.collection('drivers').doc(driverId);
    final queueRef = terminalRef.collection('queue').doc(driverId);
    await firestore.runTransaction<void>((txn) async {
      final terminalSnapshot = await txn.get(terminalRef);
      final shiftRef = firestore.collection('shifts').doc('$shiftId');
      final shiftSnapshot = await txn.get(shiftRef);
      final driverSnapshot = await txn.get(driverRef);
      final queueSnapshot = await txn.get(queueRef);
      final terminal = terminalSnapshot.data();
      final ids = terminal == null ? <String>[] : _queueIds(terminal);
      ids.remove(driverId);
      if (terminal != null) {
        final updates = <String, Object>{
          'queueOrder': ids,
          'updatedAt': FieldValue.serverTimestamp(),
        };
        final dispatch = terminal['currentDispatch'];
        if (dispatch is Map && dispatch['driverId'] == driverId) {
          updates['currentDispatch'] = FieldValue.delete();
        }
        txn.update(terminalRef, updates);
      }
      if (queueSnapshot.exists) txn.delete(queueRef);
      if (driverSnapshot.exists) {
        txn.update(driverRef, {
          'shiftStatus': 'ended',
          'activeShiftId': null,
          'passengers': passengers,
          'quotaCompletion': quota <= 0 ? 0.0 : passengers / quota,
          'queueStatus': 'idle',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      final shiftUpdate = {
          'passengers': passengers,
          'quota': quota,
          'tripCount': tripCount,
          'status': 'ended',
          'endReason': reason,
          'endedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
      };
      if (shiftSnapshot.exists) {
        txn.update(shiftRef, shiftUpdate);
      } else {
        txn.set(shiftRef, {'id': shiftId, 'driverId': driverId, ...shiftUpdate});
      }
    });
  }

  Future<String?> dispatchNext() async {
    final firestore = _requireFirestore();
    final terminalRef = firestore.collection('terminals').doc(terminalId);
    final queue = terminalRef.collection('queue');
    return firestore.runTransaction<String?>((txn) async {
      final terminalSnapshot = await txn.get(terminalRef);
      final terminal = terminalSnapshot.data();
      if (terminal == null) {
        throw StateError('The demonstration terminal has not been initialized.');
      }
      final ids = _queueIds(terminal);
      final queueRefs = ids.map(queue.doc).toList();
      final driverRefs = ids
          .map((id) => firestore.collection('drivers').doc(id))
          .toList();
      final queueSnapshots =
          await Future.wait(queueRefs.map((ref) => txn.get(ref)).toList());
      final driverSnapshots =
          await Future.wait(driverRefs.map((ref) => txn.get(ref)).toList());
      final entries = <QueueEntry>[];
      for (var index = 0; index < ids.length; index++) {
        final queueData = queueSnapshots[index].data();
        final driverData = driverSnapshots[index].data();
        if (queueData == null) continue;
        final entry = _queueEntryFromData(ids[index], queueData);
        final profileQuota = driverData?['dailyQuota'] as int? ?? entry.quota;
        final profilePassengers =
            driverData?['passengers'] as int? ?? entry.passengers;
        final activeShiftId = driverData?['activeShiftId'] as int?;
        final isEligible = entry.eligible &&
            driverData?['shiftStatus'] == 'active' &&
            activeShiftId == entry.activeShiftId &&
            profileQuota > profilePassengers;
        entries.add(
          QueueEntry(
            id: entry.id,
            name: entry.name,
            bodyNo: entry.bodyNo,
            passengers: profilePassengers,
            skips: entry.skips,
            quota: profileQuota,
            quotaCompletion: profileQuota <= 0
                ? 0
                : profilePassengers / profileQuota,
            arrivedAt: entry.arrivedAt,
            arrivalOrder: entry.arrivalOrder,
            eligible: isEligible,
            activeShiftId: entry.activeShiftId,
          ),
        );
      }
      final currentDispatch = terminal['currentDispatch'];
      if (currentDispatch is Map) {
        final assignedId = currentDispatch['driverId'] as String?;
        if (assignedId != null &&
            entries.any((entry) => entry.id == assignedId && entry.eligible)) {
          return assignedId;
        }
      }

      final next = pickNext(entries);
      if (next == null) return null;
      final dispatchCount = (terminal['dispatchCount'] as int? ?? 0) + 1;
      txn.update(terminalRef, {
        'currentDispatch': {
          'driverId': next.id,
          'arrivalOrder': next.arrivalOrder,
          'dispatchCount': dispatchCount,
          'assignedAt': FieldValue.serverTimestamp(),
        },
        'dispatchCount': dispatchCount,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return next.id;
    });
  }

  List<String> _queueIds(Map<String, dynamic> terminal) {
    final value = terminal['queueOrder'];
    if (value is! List) return [];
    return value.whereType<String>().toList();
  }

  QueueEntry _queueEntryFromData(String id, Map<String, dynamic> data) {
    final arrivedAt = data['arrivedAt'] as Timestamp?;
    return QueueEntry(
      id: id,
      name: data['name'] as String? ?? id,
      bodyNo: data['bodyNumber'] as String? ?? 'N/A',
      passengers: data['passengers'] as int? ?? 0,
      skips: data['skips'] as int? ?? 0,
      quota: data['quota'] as int? ?? 0,
      quotaCompletion: (data['quotaCompletion'] as num?)?.toDouble() ?? 0,
      arrivedAt: arrivedAt?.toDate(),
      arrivalOrder: data['arrivalOrder'] as int? ?? 0,
      eligible: data['eligible'] as bool? ?? true,
      activeShiftId: data['activeShiftId'] as int?,
    );
  }

  Future<void> resetQueue() async {
    final firestore = _requireFirestore();
    final queue =
        firestore.collection('terminals').doc(terminalId).collection('queue');
    final snapshot = await queue.get();
    final batch = firestore.batch();
    for (final doc in snapshot.docs) {
      batch.delete(doc.reference);
      batch.set(
        firestore.collection('drivers').doc(doc.id),
        {'queueStatus': 'idle', 'updatedAt': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );
    }
    await batch.commit();
  }

  FirebaseFirestore _requireFirestore() {
    final firestore = _firestore;
    if (firestore == null || initializationError != null) {
      throw StateError(initializationError ?? 'Firebase is not initialized.');
    }
    return firestore;
  }
}
