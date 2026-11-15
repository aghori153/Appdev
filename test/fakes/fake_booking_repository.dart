import 'package:roombook/core/slot_schedule.dart';
import 'package:roombook/domain/booking_errors.dart';
import 'package:roombook/domain/booking_policy.dart';
import 'package:roombook/domain/entities/app_user.dart';
import 'package:roombook/domain/entities/booking.dart';
import 'package:roombook/domain/entities/room.dart';
import 'package:roombook/domain/repositories/booking_repository.dart';

class FakeBookingRepository implements BookingRepository {
  FakeBookingRepository(this.now);

  DateTime now;
  final Map<String, Booking> bookings = {};
  final Map<String, String> slotLocks = {};
  int _nextId = 1;

  final Set<String> takenElsewhere = {};

  @override
  Future<String> book({
    required Room room,
    required DateTime slotStart,
    required AppUser user,
  }) async {
    await Future<void>.delayed(Duration.zero);

    final lockKey = '${room.id}/${SlotSchedule.slotKey(slotStart)}';
    BookingPolicy.ensureInFuture(slotStart, now);
    if (slotLocks.containsKey(lockKey) || takenElsewhere.contains(lockKey)) {
      throw const SlotTakenError();
    }

    final mine = {
      for (final b in bookings.values)
        if (b.userId == user.uid && b.status == BookingStatus.active)
          b.id: b.slotEnd,
    };
    BookingPolicy.ensureUnderLimit(BookingPolicy.liveOnly(mine, now));

    final id = 'b${_nextId++}';
    bookings[id] = Booking(
      id: id,
      roomId: room.id,
      roomName: room.name,
      date: SlotSchedule.dateKey(slotStart),
      slotStart: slotStart,
      slotEnd: slotStart.add(SlotSchedule.slotLength),
      userId: user.uid,
      userName: user.name,
      status: BookingStatus.active,
    );
    slotLocks[lockKey] = id;
    return id;
  }

  @override
  Future<void> cancel({
    required String bookingId,
    required AppUser actor,
  }) async {
    final b = bookings[bookingId];
    if (b == null || b.status != BookingStatus.active) {
      throw const BookingNotActiveError();
    }
    if (b.userId != actor.uid && !actor.isAdmin) throw const NotAllowedError();
    if (!actor.isAdmin && !b.canOwnerCancel(now)) {
      throw const TooLateToCancelError();
    }
    bookings[bookingId] = Booking(
      id: b.id,
      roomId: b.roomId,
      roomName: b.roomName,
      date: b.date,
      slotStart: b.slotStart,
      slotEnd: b.slotEnd,
      userId: b.userId,
      userName: b.userName,
      status: BookingStatus.cancelled,
    );
    slotLocks.removeWhere((_, id) => id == bookingId);
  }

  @override
  Future<void> checkIn({
    required String bookingId,
    required AppUser user,
  }) async {}

  @override
  Stream<List<Booking>> watchRoomDay(String roomId, String date) =>
      const Stream.empty();

  @override
  Stream<List<Booking>> watchUpcoming(String uid, DateTime now) =>
      const Stream.empty();

  @override
  Future<BookingPage> fetchPast(
    String uid,
    DateTime now, {
    Object? after,
    int pageSize = 10,
  }) async => const BookingPage(items: [], cursor: null, hasMore: false);
}
