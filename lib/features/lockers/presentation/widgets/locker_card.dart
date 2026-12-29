import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../domain/entities/locker.dart';

class LockerCard extends StatelessWidget {
  const LockerCard({
    super.key,
    required this.locker,
    required this.currentUserId,
    required this.onBook,
    required this.onRelease,
  });

  final Locker locker;
  final String currentUserId;
  final VoidCallback onBook;
  final VoidCallback onRelease;

  @override
  Widget build(BuildContext context) {
    final isMine = locker.isHeldBy(currentUserId);
    final (color, icon, label) = isMine
        ? (AppColors.mine, Icons.lock_person, 'Booked by you')
        : locker.isAvailable
            ? (AppColors.available, Icons.lock_open, 'Available')
            : (AppColors.taken, Icons.lock, 'Booked by someone else');

    return Card(
      color: color.withValues(alpha: 0.1),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Locker ${locker.number}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(label, style: TextStyle(color: color)),
                ],
              ),
            ),
            if (isMine)
              OutlinedButton(onPressed: onRelease, child: const Text('Release'))
            else if (locker.isAvailable)
              FilledButton(
                onPressed: onBook,
                style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                child: const Text('Book'),
              ),
          ],
        ),
      ),
    );
  }
}
