import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/slot_schedule.dart';
import '../../domain/entities/booking.dart';
import '../error_text.dart';
import '../providers/booking_providers.dart';
import '../providers/core_providers.dart';

class MyBookingsScreen extends ConsumerWidget {
  const MyBookingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final upcoming = ref.watch(myUpcomingBookingsProvider);
    final past = ref.watch(pastBookingsProvider);
    final now = ref.read(clockProvider)();

    return RefreshIndicator(
      onRefresh: () => ref.refresh(pastBookingsProvider.future),
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          const _Header('Upcoming'),
          ...upcoming.when(
            loading:
                () => [
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ],
            error: (e, _) => [_Message('Could not load bookings: $e')],
            data:
                (list) =>
                    list.isEmpty
                        ? [
                          const _Message(
                            'No upcoming bookings. Pick a green slot on the Rooms tab.',
                          ),
                        ]
                        : list
                            .map(
                              (b) => _BookingTile(
                                booking: b,
                                now: now,
                                showActions: true,
                              ),
                            )
                            .toList(),
          ),
          const SizedBox(height: 12),
          const _Header('Past'),
          ...past.when(
            loading:
                () => [
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ],
            error: (e, _) => [_Message('Could not load history: $e')],
            data:
                (state) => [
                  if (state.items.isEmpty) const _Message('Nothing here yet.'),
                  ...state.items.map((b) => _BookingTile(booking: b, now: now)),
                  if (state.hasMore)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: OutlinedButton(
                        onPressed:
                            state.loadingMore
                                ? null
                                : () => ref
                                    .read(pastBookingsProvider.notifier)
                                    .loadMore()
                                    .catchError((Object e) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(content: Text(errorText(e))),
                                        );
                                      }
                                    }),
                        child: Text(
                          state.loadingMore ? 'Loading…' : 'Load more',
                        ),
                      ),
                    ),
                ],
          ),
        ],
      ),
    );
  }
}

class _BookingTile extends ConsumerWidget {
  const _BookingTile({
    required this.booking,
    required this.now,
    this.showActions = false,
  });

  final Booking booking;
  final DateTime now;
  final bool showActions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = booking.statusAt(now);
    final controller = ref.read(bookingControllerProvider.notifier);
    final time =
        '${SlotSchedule.timeLabel(booking.slotStart)}–${SlotSchedule.timeLabel(booking.slotEnd)}';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        title: Text(booking.roomName),
        subtitle: Text(
          '${DateFormat('EEE d MMM').format(booking.slotStart)} · $time',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showActions && booking.canCheckIn(now))
              TextButton(
                onPressed: () => controller.checkIn(booking.id),
                child: const Text('Check in'),
              ),
            if (showActions && booking.canOwnerCancel(now))
              TextButton(
                onPressed: () => controller.cancel(booking.id),
                child: const Text('Cancel'),
              ),
            _StatusChip(status),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip(this.status);

  final BookingStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      BookingStatus.active => Colors.green,
      BookingStatus.completed => Colors.blueGrey,
      BookingStatus.expired => Colors.orange,
      BookingStatus.cancelled => Colors.red,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(status.name, style: TextStyle(color: color, fontSize: 12)),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
  );
}
