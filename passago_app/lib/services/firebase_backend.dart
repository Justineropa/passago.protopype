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
    await _firestore!.collection('terminals').doc(terminalId).set({
      'terminalId': terminalId,
      'name': 'Demo Terminal',
      'demo': true,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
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
                eligible: data['eligible'] as bool? ?? true,
                activeShiftId: data['activeShiftId'] as int?,
              );
            }).toList());
  }

  Future<DemoAccount> addDummyDriver({
    required String name,
    required String bodyNumber,
    required int dailyQuota,
    int passengers = 0,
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
      'passengers': passengers,
      'quotaCompletion': dailyQuota <= 0 ? 0.0 : passengers / dailyQuota,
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

  /// Joins the end of the shared line. The arrival number comes from one
  /// counter on the terminal document, read and bumped inside the same
  /// transaction, so two phones joining at once can never get the same number.
  /// Needs a connection: the order of arrival is decided by the server.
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
    final queueRef = terminalRef.collection('queue').doc(driverId);
    await firestore.runTransaction<void>((txn) async {
      final snapshot = await txn.get(queueRef);
      // A real entry has an arrival number. A document without one is a
      // leftover fragment (older builds could create it), so it is replaced.
      if (snapshot.exists && snapshot.data()?['arrivalOrder'] != null) return;
      final terminal = await txn.get(terminalRef);
      final counter = terminal.data()?['nextArrivalOrder'] as int?;
      // First use: start above any number an older build may have written.
      final nextOrder = counter ?? DateTime.now().millisecondsSinceEpoch;
      txn.set(
        terminalRef,
        {'nextArrivalOrder': nextOrder + 1},
        SetOptions(merge: true),
      );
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
      txn.set(
        firestore.collection('drivers').doc(driverId),
        {'queueStatus': 'inQueue', 'updatedAt': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );
    });
  }

  /// Leaves the line to start a trip: removes the driver's entry and adds one
  /// skip to each driver in [skippedIds] (see `skippedWhenLeaving`).
  ///
  /// This is a batch, not a transaction, on purpose: Firestore keeps batches
  /// while the phone is offline and applies them in order on reconnect, so a
  /// departure is never lost. The increments add up and the delete is
  /// repeatable, so applying it twice does no harm.
  Future<void> departForTrip(
    String driverId,
    List<String> skippedIds,
  ) async {
    final firestore = _requireFirestore();
    final queue =
        firestore.collection('terminals').doc(terminalId).collection('queue');
    final batch = firestore.batch();
    for (final id in skippedIds) {
      // set(merge) so a driver who left meanwhile is not an error.
      batch.set(
        queue.doc(id),
        {
          'skips': FieldValue.increment(1),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    }
    batch.delete(queue.doc(driverId));
    batch.set(
      firestore.collection('drivers').doc(driverId),
      {'queueStatus': 'idle', 'updatedAt': FieldValue.serverTimestamp()},
      SetOptions(merge: true),
    );
    await batch.commit();
  }

  Future<void> leaveQueue(String driverId) async {
    final firestore = _requireFirestore();
    await firestore.runTransaction<void>((txn) async {
      txn.delete(firestore
          .collection('terminals')
          .doc(terminalId)
          .collection('queue')
          .doc(driverId));
      txn.set(
        firestore.collection('drivers').doc(driverId),
        {'queueStatus': 'idle', 'updatedAt': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );
    });
  }

  Future<void> setBreak(String driverId, bool onBreak) async {
    if (onBreak) {
      await leaveQueue(driverId);
    }
    await _requireFirestore().collection('drivers').doc(driverId).set({
      'queueStatus': onBreak ? 'break' : 'idle',
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Records one passenger. Safe offline and safe to repeat: the event id is
  /// the document id, and the totals written are absolute numbers (not
  /// "+1"), so a retry or a replay after reconnecting cannot double count.
  /// A batch is used (not a transaction) so Firestore queues it offline.
  /// It deliberately does not touch the queue entry: dispatch reads the
  /// driver document for the live totals.
  Future<void> recordPassengerEvent({
    required String eventId,
    required String driverId,
    required int shiftId,
    required int passengers,
    required int quota,
  }) async {
    final firestore = _requireFirestore();
    final completion = quota <= 0 ? 0.0 : passengers / quota;
    final batch = firestore.batch();
    batch.set(firestore.collection('passenger_events').doc(eventId), {
      'eventId': eventId,
      'driverId': driverId,
      'shiftId': shiftId,
      'passengers': passengers,
      'recordedAt': FieldValue.serverTimestamp(),
      'synced': true,
    });
    batch.set(
      firestore.collection('drivers').doc(driverId),
      {
        'passengers': passengers,
        'quotaCompletion': completion,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    batch.set(
      firestore.collection('shifts').doc('$shiftId'),
      {
        'id': shiftId,
        'driverId': driverId,
        'passengers': passengers,
        'quota': quota,
        'quotaCompletion': completion,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    await batch.commit();
  }

  Future<void> startShift({
    required String driverId,
    required int shiftId,
    required String shift,
    required int quota,
  }) async {
    final firestore = _requireFirestore();
    final batch = firestore.batch();
    batch.set(
      firestore.collection('drivers').doc(driverId),
      {
        'shiftStatus': 'active',
        'activeShiftId': shiftId,
        'shift': shift,
        'dailyQuota': quota,
        'passengers': 0,
        'quotaCompletion': 0.0,
        'queueStatus': 'idle',
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
    batch.set(firestore.collection('shifts').doc('$shiftId'), {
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
    await batch.commit();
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
    await firestore.runTransaction<void>((txn) async {
      txn.set(
        firestore.collection('drivers').doc(driverId),
        {
          'shiftStatus': 'ended',
          'activeShiftId': null,
          'passengers': passengers,
          'quotaCompletion': quota <= 0 ? 0.0 : passengers / quota,
          'queueStatus': 'idle',
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      txn.set(
        firestore.collection('shifts').doc('$shiftId'),
        {
          'passengers': passengers,
          'quota': quota,
          'tripCount': tripCount,
          'status': 'ended',
          'endReason': reason,
          'endedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      txn.delete(
        firestore
            .collection('terminals')
            .doc(terminalId)
            .collection('queue')
            .doc(driverId),
      );
    });
  }

  /// Dispatches the next driver in one transaction, so two phones pressing
  /// at the same time cannot give the same turn twice.
  ///
  /// [expectedDriverId] is who this phone showed as "Next". If the decision
  /// has changed by the time the transaction runs (another phone dispatched
  /// first), nothing happens and null is returned.
  ///
  /// The Flutter SDK cannot run a query inside a transaction, so the queue
  /// documents are listed first and then each one is re-read inside the
  /// transaction; a document deleted in between simply drops out. Needs a
  /// connection.
  Future<String?> dispatchNext({String? expectedDriverId}) async {
    final firestore = _requireFirestore();
    final queue =
        firestore.collection('terminals').doc(terminalId).collection('queue');
    final snapshot = await queue
        .orderBy('arrivalOrder')
        .get(const GetOptions(source: Source.server));
    final refs = snapshot.docs.map((doc) => doc.reference).toList();
    return firestore.runTransaction<String?>((txn) async {
      final docs = await Future.wait(refs.map((ref) => txn.get(ref)));
      final live = docs.where((doc) => doc.exists).toList();
      // Live totals come from the driver documents (they carry the newest
      // passenger count and quota); the queue entry is the fallback.
      final driverDocs = await Future.wait(
        live.map((doc) => txn.get(firestore.collection('drivers').doc(doc.id))),
      );
      final entries = <QueueEntry>[];
      for (var i = 0; i < live.length; i++) {
        final data = live[i].data() ?? <String, dynamic>{};
        final driver = driverDocs[i].data() ?? <String, dynamic>{};
        final arrived = data['arrivedAt'] as Timestamp?;
        entries.add(QueueEntry(
          id: live[i].id,
          name: (data['name'] as String?) ?? live[i].id,
          bodyNo: (data['bodyNumber'] as String?) ?? 'N/A',
          passengers:
              (driver['passengers'] ?? data['passengers'] ?? 0) as int,
          skips: data['skips'] as int? ?? 0,
          quota: (driver['dailyQuota'] ?? data['quota'] ?? 0) as int,
          arrivedAt: arrived?.toDate(),
          eligible: data['eligible'] as bool? ?? true,
        ));
      }
      final next = pickNext(entries);
      if (next == null) return null;
      if (expectedDriverId != null && next.id != expectedDriverId) {
        return null;
      }
      for (final id in skippedWhenLeaving(entries, next.id)) {
        txn.update(queue.doc(id), {
          'skips': FieldValue.increment(1),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      txn.delete(queue.doc(next.id));
      txn.set(
        firestore.collection('drivers').doc(next.id),
        {'queueStatus': 'idle', 'updatedAt': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );
      return next.id;
    });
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
