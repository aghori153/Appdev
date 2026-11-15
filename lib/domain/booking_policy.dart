import 'booking_errors.dart';

class BookingPolicy {
  static const int maxActive = 2;

  static Map<String, DateTime> liveOnly(
    Map<String, DateTime> activeBookings,
    DateTime now,
  ) {
    return Map.fromEntries(
      activeBookings.entries.where((e) => e.value.isAfter(now)),
    );
  }

  static void ensureUnderLimit(Map<String, DateTime> live) {
    if (live.length >= maxActive) {
      throw const BookingLimitError(maxActive);
    }
  }

  static void ensureInFuture(DateTime slotStart, DateTime now) {
    if (!slotStart.isAfter(now)) {
      throw const SlotInPastError();
    }
  }
}
