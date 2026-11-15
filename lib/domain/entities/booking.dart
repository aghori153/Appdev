enum BookingStatus { active, cancelled, expired, completed }

BookingStatus bookingStatusFrom(String? raw) => BookingStatus.values.firstWhere(
  (s) => s.name == raw,
  orElse: () => BookingStatus.active,
);

class Booking {
  final String id;
  final String roomId;
  final String roomName;
  final String date;
  final DateTime slotStart;
  final DateTime slotEnd;
  final String userId;
  final String userName;
  final BookingStatus status;
  final DateTime? createdAt;

  const Booking({
    required this.id,
    required this.roomId,
    required this.roomName,
    required this.date,
    required this.slotStart,
    required this.slotEnd,
    required this.userId,
    required this.userName,
    required this.status,
    this.createdAt,
  });

  BookingStatus statusAt(DateTime now) {
    if (status == BookingStatus.active && !slotEnd.isAfter(now)) {
      return BookingStatus.expired;
    }
    return status;
  }

  bool canOwnerCancel(DateTime now) =>
      status == BookingStatus.active && now.isBefore(slotStart);

  bool canCheckIn(DateTime now) =>
      status == BookingStatus.active &&
      !now.isBefore(slotStart) &&
      now.isBefore(slotEnd);
}
