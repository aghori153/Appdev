import '../entities/app_user.dart';
import '../entities/booking.dart';
import '../entities/room.dart';

class BookingPage {
  final List<Booking> items;
  final Object? cursor;
  final bool hasMore;

  const BookingPage({
    required this.items,
    required this.cursor,
    required this.hasMore,
  });
}

abstract class BookingRepository {
  Stream<List<Booking>> watchRoomDay(String roomId, String date);

  Stream<List<Booking>> watchUpcoming(String uid, DateTime now);

  Future<BookingPage> fetchPast(
    String uid,
    DateTime now, {
    Object? after,
    int pageSize = 10,
  });

  Future<String> book({
    required Room room,
    required DateTime slotStart,
    required AppUser user,
  });

  Future<void> cancel({required String bookingId, required AppUser actor});

  Future<void> checkIn({required String bookingId, required AppUser user});
}
