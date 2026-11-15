import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/slot_schedule.dart';
import '../domain/booking_errors.dart';
import '../domain/booking_policy.dart';
import '../domain/entities/app_user.dart';
import '../domain/entities/booking.dart';
import '../domain/entities/room.dart';
import '../domain/repositories/booking_repository.dart';

class FirestoreBookingRepository implements BookingRepository {
  FirestoreBookingRepository(this._db, {DateTime Function()? clock})
    : _now = clock ?? DateTime.now;

  final FirebaseFirestore _db;
  final DateTime Function() _now;

  CollectionReference<Map<String, dynamic>> get _bookings =>
      _db.collection('bookings');

  DocumentReference<Map<String, dynamic>> _slotLock(
    String roomId,
    String key,
  ) => _db.collection('rooms').doc(roomId).collection('slots').doc(key);

  @override
  Stream<List<Booking>> watchRoomDay(String roomId, String date) {
    return _bookings
        .where('roomId', isEqualTo: roomId)
        .where('date', isEqualTo: date)
        .where('status', isEqualTo: BookingStatus.active.name)
        .orderBy('slotStart')
        .snapshots()
        .map((snap) => snap.docs.map(_toBooking).toList());
  }

  @override
  Stream<List<Booking>> watchUpcoming(String uid, DateTime now) {
    return _bookings
        .where('userId', isEqualTo: uid)
        .where('status', isEqualTo: BookingStatus.active.name)
        .where('slotEnd', isGreaterThan: Timestamp.fromDate(now))
        .orderBy('slotEnd')
        .snapshots()
        .map((snap) => snap.docs.map(_toBooking).toList());
  }

  @override
  Future<BookingPage> fetchPast(
    String uid,
    DateTime now, {
    Object? after,
    int pageSize = 10,
  }) async {
    Query<Map<String, dynamic>> query = _bookings
        .where('userId', isEqualTo: uid)
        .where(
          'status',
          whereIn: [BookingStatus.active.name, BookingStatus.completed.name],
        )
        .where('slotEnd', isLessThanOrEqualTo: Timestamp.fromDate(now))
        .orderBy('slotEnd', descending: true)
        .limit(pageSize);

    if (after is DocumentSnapshot) {
      query = query.startAfterDocument(after);
    }

    final snap = await query.get();
    return BookingPage(
      items: snap.docs.map(_toBooking).toList(),
      cursor: snap.docs.isEmpty ? after : snap.docs.last,
      hasMore: snap.docs.length == pageSize,
    );
  }

  @override
  Future<String> book({
    required Room room,
    required DateTime slotStart,
    required AppUser user,
  }) async {
    final slotEnd = slotStart.add(SlotSchedule.slotLength);
    final key = SlotSchedule.slotKey(slotStart);
    final lockRef = _slotLock(room.id, key);
    final userRef = _db.collection('users').doc(user.uid);
    final bookingRef = _bookings.doc();

    try {
      return await _guard(
        () => _transact((tx) async {
          final lockSnap = await tx.get(lockRef);
          final userSnap = await tx.get(userRef);
          final now = _now();

          BookingPolicy.ensureInFuture(slotStart, now);

          if (lockSnap.exists && lockSnap.data()?['bookingId'] != null) {
            throw const SlotTakenError();
          }

          final live = BookingPolicy.liveOnly(_activeMap(userSnap.data()), now);
          BookingPolicy.ensureUnderLimit(live);

          tx.set(bookingRef, {
            'roomId': room.id,
            'roomName': room.name,
            'date': SlotSchedule.dateKey(slotStart),
            'slotKey': key,
            'slotStart': Timestamp.fromDate(slotStart),
            'slotEnd': Timestamp.fromDate(slotEnd),
            'userId': user.uid,
            'userName': user.name,
            'status': BookingStatus.active.name,
            'createdAt': FieldValue.serverTimestamp(),
          });

          tx.set(lockRef, {'bookingId': bookingRef.id, 'userId': user.uid});

          tx.update(userRef, {
            'activeBookings': {
              for (final e in live.entries) e.key: Timestamp.fromDate(e.value),
              bookingRef.id: Timestamp.fromDate(slotEnd),
            },
          });

          return bookingRef.id;
        }),
      );
    } on NotAllowedError {
      final lock = await lockRef.get();
      if (lock.data()?['bookingId'] != null) throw const SlotTakenError();
      rethrow;
    }
  }

  @override
  Future<void> cancel({required String bookingId, required AppUser actor}) {
    final bookingRef = _bookings.doc(bookingId);

    return _guard(
      () => _transact((tx) async {
        final bookingSnap = await tx.get(bookingRef);
        if (!bookingSnap.exists) throw const BookingNotActiveError();

        final booking = _toBooking(bookingSnap);
        final lockRef = _slotLock(
          booking.roomId,
          SlotSchedule.slotKey(booking.slotStart),
        );
        final lockSnap = await tx.get(lockRef);
        final now = _now();

        if (booking.status != BookingStatus.active) {
          throw const BookingNotActiveError();
        }

        final isOwner = booking.userId == actor.uid;
        if (!isOwner && !actor.isAdmin) throw const NotAllowedError();
        if (!actor.isAdmin && !booking.canOwnerCancel(now)) {
          throw const TooLateToCancelError();
        }

        tx.update(bookingRef, {
          'status': BookingStatus.cancelled.name,
          'cancelledBy': actor.uid,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        if (lockSnap.data()?['bookingId'] == bookingId) {
          tx.update(lockRef, {'bookingId': null, 'userId': null});
        }

        tx.update(_db.collection('users').doc(booking.userId), {
          'activeBookings.$bookingId': FieldValue.delete(),
        });
      }),
    );
  }

  @override
  Future<void> checkIn({required String bookingId, required AppUser user}) {
    final bookingRef = _bookings.doc(bookingId);

    return _guard(
      () => _transact((tx) async {
        final snap = await tx.get(bookingRef);
        if (!snap.exists) throw const BookingNotActiveError();

        final booking = _toBooking(snap);
        if (booking.userId != user.uid) throw const NotAllowedError();
        if (!booking.canCheckIn(_now())) throw const CheckInWindowError();

        tx.update(bookingRef, {
          'status': BookingStatus.completed.name,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.update(_db.collection('users').doc(user.uid), {
          'activeBookings.$bookingId': FieldValue.delete(),
        });
      }),
    );
  }

  Future<T> _transact<T>(Future<T> Function(Transaction tx) body) async {
    BookingError? failure;
    final result = await _db.runTransaction<T?>((tx) async {
      failure = null;
      try {
        return await body(tx);
      } on BookingError catch (e) {
        failure = e;
        return null;
      }
    });
    if (failure != null) throw failure!;
    return result as T;
  }

  Future<T> _guard<T>(Future<T> Function() body) async {
    try {
      return await body();
    } on BookingError {
      rethrow;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') throw const NotAllowedError();
      if (e.code == 'aborted') throw const BusyError();
      rethrow;
    }
  }

  Map<String, DateTime> _activeMap(Map<String, dynamic>? userData) {
    final raw = userData?['activeBookings'];
    if (raw is! Map) return {};
    return {
      for (final e in raw.entries)
        if (e.value is Timestamp)
          e.key as String: (e.value as Timestamp).toDate(),
    };
  }

  Booking _toBooking(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data()!;
    return Booking(
      id: doc.id,
      roomId: d['roomId'] as String,
      roomName: d['roomName'] as String? ?? d['roomId'] as String,
      date: d['date'] as String,
      slotStart: (d['slotStart'] as Timestamp).toDate(),
      slotEnd: (d['slotEnd'] as Timestamp).toDate(),
      userId: d['userId'] as String,
      userName: d['userName'] as String? ?? '',
      status: bookingStatusFrom(d['status'] as String?),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
