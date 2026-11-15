import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/booking_providers.dart';
import '../widgets/date_selector.dart';
import '../widgets/slot_strip.dart';

class RoomsScreen extends ConsumerWidget {
  const RoomsScreen({super.key, this.adminMode = false});

  final bool adminMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = ref.watch(selectedDateProvider);
    final rooms = ref.watch(roomsProvider);

    return Column(
      children: [
        const DateSelector(),
        const SlotLegend(),
        const SizedBox(height: 4),
        Expanded(
          child: rooms.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Could not load rooms: $e')),
            data: (list) {
              if (list.isEmpty) {
                return const Center(
                  child: Text('No rooms yet. Seed the rooms collection.'),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.only(bottom: 16),
                itemCount: list.length,
                itemBuilder:
                    (_, i) =>
                        RoomCard(room: list[i], day: day, adminMode: adminMode),
              );
            },
          ),
        ),
      ],
    );
  }
}
