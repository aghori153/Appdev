sealed class BookingError implements Exception {
  const BookingError();
  String get message;
}

class SlotTakenError extends BookingError {
  const SlotTakenError();
  @override
  String get message => 'Someone just booked this — pick another slot';
}

class BookingLimitError extends BookingError {
  final int limit;
  const BookingLimitError(this.limit);
  @override
  String get message =>
      'You already have $limit active bookings. Cancel or use one first.';
}

class SlotInPastError extends BookingError {
  const SlotInPastError();
  @override
  String get message => 'That slot has already started.';
}

class BookingNotActiveError extends BookingError {
  const BookingNotActiveError();
  @override
  String get message => 'This booking is no longer active.';
}

class TooLateToCancelError extends BookingError {
  const TooLateToCancelError();
  @override
  String get message => 'Bookings can only be cancelled before they start.';
}

class NotAllowedError extends BookingError {
  const NotAllowedError();
  @override
  String get message => 'You are not allowed to change this booking.';
}

class CheckInWindowError extends BookingError {
  const CheckInWindowError();
  @override
  String get message => 'You can only check in during your slot.';
}

class BusyError extends BookingError {
  const BusyError();
  @override
  String get message => 'Lots of people are booking right now. Try again.';
}
