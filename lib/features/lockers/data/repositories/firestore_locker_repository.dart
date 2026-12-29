import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/locker.dart';
import '../../domain/failures/locker_failure.dart';
import '../../domain/repositories/locker_repository.dart';
import '../models/locker_model.dart';

class FirestoreLockerRepository implements LockerRepository {
  FirestoreLockerRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _lockers =>
      _firestore.collection('lockers');

  CollectionReference<Map<String, dynamic>> get _bookings =>
      _firestore.collection('bookings');

  @override
  Stream<List<Locker>> watchLockers() {
    return _lockers
        .orderBy('lockerNumber')
        .snapshots()
        .map<List<Locker>>(
          (snapshot) => snapshot.docs.map(LockerModel.fromFirestore).toList(),
        )
        .handleError((Object error) {
      if (error is FirebaseException) {
        throw LockerFailure(_messageFor(error.code));
      }
      throw const LockerFailure('Could not load lockers.');
    });
  }

  @override
  Future<void> addLockers(int count) async {
    final batch = _firestore.batch();
    for (var number = 1; number <= count; number++) {
      batch.set(_lockers.doc('$number'), LockerModel.newLockerData(number));
    }
    try {
      await batch.commit();
    } on FirebaseException catch (e) {
      throw LockerFailure(_messageFor(e.code));
    }
  }

  @override
  Future<void> bookLocker({
    required String lockerId,
    required String userId,
  }) async {
    final lockerRef = _lockers.doc(lockerId);
    final bookingRef = _bookings.doc(userId);
    final LockerFailure? failure;

    try {
      failure = await _firestore.runTransaction<LockerFailure?>((tx) async {
        final locker = await tx.get(lockerRef);
        final booking = await tx.get(bookingRef);

        final problem = _bookingProblem(locker, booking);
        if (problem != null) return problem;

        tx.update(lockerRef, LockerModel.bookedData(userId));
        tx.set(bookingRef, {
          'lockerId': lockerId,
          'userId': userId,
          'bookedAt': FieldValue.serverTimestamp(),
        });
        return null;
      });
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        final problem =
            _bookingProblem(await lockerRef.get(), await bookingRef.get());
        if (problem != null) throw problem;
      }
      throw LockerFailure(_messageFor(e.code));
    }

    if (failure != null) throw failure;
  }

  @override
  Future<void> releaseLocker({
    required String lockerId,
    required String userId,
  }) async {
    final lockerRef = _lockers.doc(lockerId);
    final LockerFailure? failure;

    try {
      failure = await _firestore.runTransaction<LockerFailure?>((tx) async {
        final snapshot = await tx.get(lockerRef);
        if (!LockerModel.fromFirestore(snapshot).isHeldBy(userId)) {
          return const NotYours();
        }

        tx.update(lockerRef, LockerModel.availableData);
        tx.delete(_bookings.doc(userId));
        return null;
      });
    } on FirebaseException catch (e) {
      throw LockerFailure(_messageFor(e.code));
    }

    if (failure != null) throw failure;
  }

  LockerFailure? _bookingProblem(
    DocumentSnapshot<Map<String, dynamic>> locker,
    DocumentSnapshot<Map<String, dynamic>> booking,
  ) {
    if (!locker.exists) {
      return const LockerFailure('This locker no longer exists.');
    }
    if (booking.exists) return const AlreadyHolding();
    if (!LockerModel.fromFirestore(locker).isAvailable) {
      return const LockerTaken();
    }
    return null;
  }

  String _messageFor(String code) {
    switch (code) {
      case 'permission-denied':
        return 'You do not have permission to do that.';
      case 'unavailable':
        return 'You appear to be offline. Try again shortly.';
      default:
        return 'Something went wrong. Please try again.';
    }
  }
}
