import 'package:flutter_test/flutter_test.dart';
import 'package:roombook/core/slot_schedule.dart';
import 'package:roombook/domain/booking_errors.dart';
import 'package:roombook/domain/booking_policy.dart';
import 'package:roombook/domain/entities/booking.dart';
import 'package:roombook/domain/repositories/auth_repository.dart';

void main() {
  test('a day has the right number of slots from 9:00 to the last start', () {
    final slots = SlotSchedule.slotsFor(DateTime(2026, 11, 16));
    expect(slots, hasLength(SlotSchedule.slotsPerDay));
    expect(slots.first, DateTime(2026, 11, 16, 9, 0));
    expect(
      slots.last.add(SlotSchedule.slotLength),
      DateTime(2026, 11, 16, 21, 0),
    );
  });

  test('slot key is stable for the same room/date/start', () {
    expect(
      SlotSchedule.slotKey(DateTime(2026, 1, 5, 9, 30)),
      '2026-01-05_0930',
    );
  });

  test('policy drops ended bookings and blocks at the cap', () {
    final now = DateTime(2026, 11, 16, 12);
    final live = BookingPolicy.liveOnly({
      'old': DateTime(2026, 11, 16, 11),
      'a': DateTime(2026, 11, 17, 10),
      'b': DateTime(2026, 11, 18, 10),
    }, now);

    expect(live.keys, ['a', 'b']);
    expect(
      () => BookingPolicy.ensureUnderLimit(live),
      throwsA(isA<BookingLimitError>()),
    );
  });

  test('an active booking whose end has passed shows as expired', () {
    final b = Booking(
      id: 'x',
      roomId: 'r1',
      roomName: 'Room-9220-1',
      date: '2026-11-16',
      slotStart: DateTime(2026, 11, 16, 10),
      slotEnd: DateTime(2026, 11, 16, 10, 30),
      userId: 'u1',
      userName: 'Ali',
      status: BookingStatus.active,
    );
    expect(b.statusAt(DateTime(2026, 11, 16, 10, 15)), BookingStatus.active);
    expect(b.statusAt(DateTime(2026, 11, 16, 10, 30)), BookingStatus.expired);
  });

  test('only university emails pass the client-side check', () {
    expect(EmailDomain.isAllowed('a.ghori.29220@khi.iba.edu.pk'), isTrue);
    expect(EmailDomain.isAllowed('someone@iba.edu.pk'), isTrue);
    expect(EmailDomain.isAllowed('someone@gmail.com'), isFalse);
    expect(EmailDomain.isAllowed('x@notiba.edu.pk'), isFalse);
  });
}
