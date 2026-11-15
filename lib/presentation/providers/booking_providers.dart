import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/booking_errors.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/entities/booking.dart';
import '../../domain/entities/room.dart';
import '../../domain/repositories/booking_repository.dart';
import 'auth_providers.dart';
import 'core_providers.dart';

typedef RoomDay = ({String roomId, String date});

final roomsProvider = StreamProvider<List<Room>>(
  (ref) => ref.watch(roomRepositoryProvider).watchRooms(),
);

final selectedDateProvider = StateProvider<DateTime>((ref) {
  final now = ref.read(clockProvider)();
  return DateTime(now.year, now.month, now.day);
});

final roomDayBookingsProvider = StreamProvider.autoDispose
    .family<List<Booking>, RoomDay>(
      (ref, key) => ref
          .watch(bookingRepositoryProvider)
          .watchRoomDay(key.roomId, key.date),
    );

final myUpcomingBookingsProvider = StreamProvider.autoDispose<List<Booking>>((
  ref,
) {
  final uid = ref.watch(authUidProvider).valueOrNull;
  if (uid == null) return Stream.value(const []);
  return ref
      .watch(bookingRepositoryProvider)
      .watchUpcoming(uid, ref.read(clockProvider)());
});

enum BookingAction { booked, cancelled, checkedIn }

class BookingController extends AsyncNotifier<BookingAction?> {
  @override
  BookingAction? build() => null;

  Future<void> book(Room room, DateTime slotStart) => _run(
    BookingAction.booked,
    (repo, user) => repo.book(room: room, slotStart: slotStart, user: user),
  );

  Future<void> cancel(String bookingId) => _run(
    BookingAction.cancelled,
    (repo, user) => repo.cancel(bookingId: bookingId, actor: user),
  );

  Future<void> checkIn(String bookingId) => _run(
    BookingAction.checkedIn,
    (repo, user) => repo.checkIn(bookingId: bookingId, user: user),
  );

  Future<void> _run(
    BookingAction action,
    Future<Object?> Function(BookingRepository repo, AppUser user) task,
  ) async {
    if (state.isLoading) return;
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final user = ref.read(currentUserProvider).valueOrNull;
      if (user == null) throw const NotAllowedError();
      await task(ref.read(bookingRepositoryProvider), user);
      return action;
    });
  }
}

final bookingControllerProvider =
    AsyncNotifierProvider<BookingController, BookingAction?>(
      BookingController.new,
    );

class PastBookingsState {
  final List<Booking> items;
  final Object? cursor;
  final bool hasMore;
  final bool loadingMore;

  const PastBookingsState({
    this.items = const [],
    this.cursor,
    this.hasMore = false,
    this.loadingMore = false,
  });

  PastBookingsState copyWith({bool? loadingMore}) => PastBookingsState(
    items: items,
    cursor: cursor,
    hasMore: hasMore,
    loadingMore: loadingMore ?? this.loadingMore,
  );
}

class PastBookings extends AsyncNotifier<PastBookingsState> {
  @override
  Future<PastBookingsState> build() async {
    final uid = ref.watch(authUidProvider).valueOrNull;
    if (uid == null) return const PastBookingsState();
    final page = await ref
        .read(bookingRepositoryProvider)
        .fetchPast(uid, ref.read(clockProvider)());
    return PastBookingsState(
      items: page.items,
      cursor: page.cursor,
      hasMore: page.hasMore,
    );
  }

  Future<void> loadMore() async {
    final current = state.valueOrNull;
    final uid = ref.read(authUidProvider).valueOrNull;
    if (current == null || uid == null) return;
    if (!current.hasMore || current.loadingMore) return;

    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final page = await ref
          .read(bookingRepositoryProvider)
          .fetchPast(uid, ref.read(clockProvider)(), after: current.cursor);
      state = AsyncData(
        PastBookingsState(
          items: [...current.items, ...page.items],
          cursor: page.cursor,
          hasMore: page.hasMore,
        ),
      );
    } catch (_) {
      state = AsyncData(current.copyWith(loadingMore: false));
      rethrow;
    }
  }
}

final pastBookingsProvider =
    AsyncNotifierProvider<PastBookings, PastBookingsState>(PastBookings.new);
