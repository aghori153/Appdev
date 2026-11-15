import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/slot_schedule.dart';
import '../../domain/entities/booking.dart';
import '../../domain/entities/room.dart';
import '../providers/auth_providers.dart';
import '../providers/booking_providers.dart';
import '../providers/core_providers.dart';

enum SlotState { free, mine, taken, past }

class SlotColors {
  static const free = Color(0xFF2E9E5B);
  static const mine = Color(0xFF2F6FDE);
  static const taken = Color(0xFFD64545);
  static const past = Color(0xFFBDBDBD);

  static Color of(SlotState s) => switch (s) {
    SlotState.free => free,
    SlotState.mine => mine,
    SlotState.taken => taken,
    SlotState.past => past,
  };
}

class RoomCard extends StatelessWidget {
  const RoomCard({
    super.key,
    required this.room,
    required this.day,
    this.adminMode = false,
  });

  final Room room;
  final DateTime day;
  final bool adminMode;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(room.name, style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                Text(
                  'Floor ${room.floor} · ${room.capacity} seats',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 8),
            SlotStrip(room: room, day: day, adminMode: adminMode),
          ],
        ),
      ),
    );
  }
}

class SlotStrip extends ConsumerWidget {
  const SlotStrip({
    super.key,
    required this.room,
    required this.day,
    this.adminMode = false,
  });

  final Room room;
  final DateTime day;
  final bool adminMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (roomId: room.id, date: SlotSchedule.dateKey(day));
    final bookingsAsync = ref.watch(roomDayBookingsProvider(key));
    final myUid = ref.watch(authUidProvider).valueOrNull;
    final now = ref.read(clockProvider)();

    return bookingsAsync.when(
      loading:
          () => const SizedBox(
            height: 44,
            child: Center(child: LinearProgressIndicator()),
          ),
      error:
          (e, _) => Text(
            'Could not load slots: $e',
            style: const TextStyle(color: Colors.red),
          ),
      data: (bookings) {
        final bySlot = {
          for (final b in bookings) SlotSchedule.slotKey(b.slotStart): b,
        };
        final slots = SlotSchedule.slotsFor(day);

        return SizedBox(
          height: 44,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: slots.length,
            itemBuilder: (context, i) {
              final start = slots[i];
              final booking = bySlot[SlotSchedule.slotKey(start)];
              final state = _stateFor(start, booking, myUid, now);
              return _SlotCell(
                start: start,
                state: state,
                caption:
                    adminMode && booking != null
                        ? _initials(booking.userName)
                        : null,
                onTap: () => _onTap(context, ref, start, booking, state),
              );
            },
          ),
        );
      },
    );
  }

  SlotState _stateFor(
    DateTime start,
    Booking? booking,
    String? myUid,
    DateTime now,
  ) {
    if (booking != null) {
      return booking.userId == myUid ? SlotState.mine : SlotState.taken;
    }
    if (!start.isAfter(now)) return SlotState.past;
    return SlotState.free;
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  Future<void> _onTap(
    BuildContext context,
    WidgetRef ref,
    DateTime start,
    Booking? booking,
    SlotState state,
  ) async {
    final controller = ref.read(bookingControllerProvider.notifier);
    final when =
        '${DateFormat('EEE d MMM').format(start)}, '
        '${SlotSchedule.timeLabel(start)}–${SlotSchedule.timeLabel(start.add(SlotSchedule.slotLength))}';

    switch (state) {
      case SlotState.free:
        final ok = await _confirm(context, 'Book ${room.name}?', when, 'Book');
        if (ok) controller.book(room, start);
      case SlotState.mine:
        final ok = await _confirm(
          context,
          'Your booking',
          '${room.name}\n$when',
          'Cancel booking',
        );
        if (ok) controller.cancel(booking!.id);
      case SlotState.taken when adminMode:
        final ok = await _confirm(
          context,
          'Booked by ${booking!.userName}',
          '${room.name}\n$when',
          'Force cancel',
        );
        if (ok) controller.cancel(booking.id);
      case SlotState.taken:
      case SlotState.past:
        return;
    }
  }

  Future<bool> _confirm(
    BuildContext context,
    String title,
    String body,
    String action,
  ) async {
    final result = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(title),
            content: Text(body),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Close'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(action),
              ),
            ],
          ),
    );
    return result ?? false;
  }
}

class _SlotCell extends StatelessWidget {
  const _SlotCell({
    required this.start,
    required this.state,
    required this.onTap,
    this.caption,
  });

  final DateTime start;
  final SlotState state;
  final VoidCallback onTap;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final color = SlotColors.of(state);
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: SizedBox(
            width: 46,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  SlotSchedule.timeLabel(start),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (caption != null)
                  Text(
                    caption!,
                    style: const TextStyle(color: Colors.white, fontSize: 10),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SlotLegend extends StatelessWidget {
  const SlotLegend({super.key});

  @override
  Widget build(BuildContext context) {
    Widget dot(Color c, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 4),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        spacing: 14,
        children: [
          dot(SlotColors.free, 'Free'),
          dot(SlotColors.taken, 'Booked'),
          dot(SlotColors.mine, 'Mine'),
          dot(SlotColors.past, 'Past'),
        ],
      ),
    );
  }
}
