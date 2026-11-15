import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/slot_schedule.dart';
import '../providers/booking_providers.dart';
import '../providers/core_providers.dart';

class DateSelector extends ConsumerWidget {
  const DateSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedDateProvider);
    final days = SlotSchedule.bookableDates(ref.read(clockProvider)());

    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: days.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final day = days[i];
          final label = i == 0 ? 'Today' : DateFormat('EEE d').format(day);
          return ChoiceChip(
            label: Text(label),
            selected: DateUtils.isSameDay(day, selected),
            onSelected:
                (_) => ref.read(selectedDateProvider.notifier).state = day,
          );
        },
      ),
    );
  }
}
