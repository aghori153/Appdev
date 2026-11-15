import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roombook/domain/booking_errors.dart';
import 'package:roombook/domain/entities/app_user.dart';
import 'package:roombook/domain/entities/room.dart';
import 'package:roombook/presentation/providers/auth_providers.dart';
import 'package:roombook/presentation/providers/booking_providers.dart';
import 'package:roombook/presentation/providers/core_providers.dart';

import 'fakes/fake_booking_repository.dart';

const ali = AppUser(
  uid: 'u1',
  name: 'Ali Khan',
  email: 'ali@khi.iba.edu.pk',
  role: 'student',
);
const sara = AppUser(
  uid: 'u2',
  name: 'Sara Ahmed',
  email: 'sara@khi.iba.edu.pk',
  role: 'student',
);
const room1 = Room(id: 'r1', name: 'Room-9220-1', floor: 1, capacity: 6);
const room2 = Room(id: 'r2', name: 'Room-9220-2', floor: 2, capacity: 6);

void main() {
  late FakeBookingRepository repo;
  final morning = DateTime(2026, 11, 16, 8, 0);
  final tenAm = DateTime(2026, 11, 16, 10, 0);

  Future<ProviderContainer> containerFor(AppUser user) async {
    final container = ProviderContainer(
      overrides: [
        bookingRepositoryProvider.overrideWithValue(repo),
        clockProvider.overrideWithValue(() => repo.now),
        currentUserProvider.overrideWith((ref) => Stream.value(user)),
      ],
    );
    addTearDown(container.dispose);
    container.listen(bookingControllerProvider, (_, _) {});
    container.listen(currentUserProvider, (_, _) {});
    await container.read(currentUserProvider.future);
    return container;
  }

  setUp(() => repo = FakeBookingRepository(morning));

  test('booking a free slot leaves the controller in data(booked)', () async {
    final c = await containerFor(ali);

    await c.read(bookingControllerProvider.notifier).book(room1, tenAm);

    expect(c.read(bookingControllerProvider).value, BookingAction.booked);
    expect(repo.bookings, hasLength(1));
  });

  test(
    'slot taken by someone else surfaces SlotTakenError, not a crash',
    () async {
      repo.takenElsewhere.add('r1/2026-11-16_1000');
      final c = await containerFor(ali);

      await c.read(bookingControllerProvider.notifier).book(room1, tenAm);

      final state = c.read(bookingControllerProvider);
      expect(state.hasError, isTrue);
      expect(state.error, isA<SlotTakenError>());
      expect(repo.bookings, isEmpty);
    },
  );

  test('a third active booking is rejected by the 2-booking cap', () async {
    final c = await containerFor(ali);
    final ctrl = c.read(bookingControllerProvider.notifier);

    await ctrl.book(room1, tenAm);
    await ctrl.book(room2, tenAm.add(const Duration(days: 3)));
    await ctrl.book(room1, tenAm.add(const Duration(hours: 2)));

    expect(c.read(bookingControllerProvider).error, isA<BookingLimitError>());
    expect(repo.bookings, hasLength(2));
  });

  test(
    'bookings whose slot has ended no longer count toward the cap',
    () async {
      final c = await containerFor(ali);
      final ctrl = c.read(bookingControllerProvider.notifier);

      await ctrl.book(room1, tenAm);
      await ctrl.book(room2, tenAm.add(const Duration(minutes: 30)));
      repo.now = DateTime(2026, 11, 16, 12, 0);
      await ctrl.book(room1, DateTime(2026, 11, 16, 15, 0));

      expect(c.read(bookingControllerProvider).value, BookingAction.booked);
      expect(repo.bookings, hasLength(3));
    },
  );

  test(
    'two students hitting the same slot together: exactly one wins',
    () async {
      final a = await containerFor(ali);
      final b = await containerFor(sara);

      await Future.wait([
        a.read(bookingControllerProvider.notifier).book(room1, tenAm),
        b.read(bookingControllerProvider.notifier).book(room1, tenAm),
      ]);

      final results = [
        a.read(bookingControllerProvider),
        b.read(bookingControllerProvider),
      ];
      expect(
        results.where((s) => s.value == BookingAction.booked),
        hasLength(1),
      );
      expect(results.where((s) => s.error is SlotTakenError), hasLength(1));
      expect(repo.bookings, hasLength(1));
    },
  );

  test('a student cannot cancel another student\'s booking', () async {
    final a = await containerFor(ali);
    await a.read(bookingControllerProvider.notifier).book(room1, tenAm);
    final bookingId = repo.bookings.keys.single;

    final b = await containerFor(sara);
    await b.read(bookingControllerProvider.notifier).cancel(bookingId);

    expect(b.read(bookingControllerProvider).error, isA<NotAllowedError>());
  });
}
