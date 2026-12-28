import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';

/// A small "What's this?" button that opens a short explanation. For the
/// ideas a first-time member may not know: deposits, bidding windows,
/// groups.
class InfoButton extends StatelessWidget {
  const InfoButton({
    super.key,
    required this.title,
    required this.points,
    this.icon = Icons.help_outline_rounded,
  });

  final String title;

  /// Each point is one short line, shown with a tick.
  final List<String> points;
  final IconData icon;

  void _open(BuildContext context) {
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: theme.colorScheme.primary),
                  AppSpacing.gapSm,
                  Expanded(
                    child: Text(title, style: theme.textTheme.titleLarge),
                  ),
                ],
              ),
              AppSpacing.gapMd,
              for (final point in points)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.check_circle_outline_rounded,
                        size: 20,
                        color: theme.colorScheme.primary,
                      ),
                      AppSpacing.gapSm,
                      Expanded(
                        child: Text(point, style: theme.textTheme.bodyMedium),
                      ),
                    ],
                  ),
                ),
              AppSpacing.gapSm,
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Got it'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: "What's this? $title",
      onPressed: () => _open(context),
      icon: Icon(icon),
      iconSize: 20,
      visualDensity: VisualDensity.compact,
    );
  }
}

/// The explanations used around the app, so the same idea is always told
/// the same way.
abstract final class Explain {
  static const biddingTitle = 'How bidding works';
  static const bidding = [
    'Each car takes offers for 7 days. The timer shows how long is left.',
    'The seller can accept any offer at any time, not just the highest.',
    'Offers must beat the top offer by at least Rs 10,000.',
    "If you're outbid, you'll get a note in Activity.",
  ];

  static const depositTitle = 'How deposits work';
  static const deposit = [
    'A small deposit (Rs 10,000 to 50,000) shows sellers you mean it.',
    "It's only held, not spent. It comes back if you don't win.",
    'If you win, it counts toward the price.',
    'Only backing out after winning loses it: 70% goes to the seller.',
  ];

  static const groupTitle = 'How groups work';
  static const group = [
    'Bid on 2 or 3 cars and buy just one. One deposit covers them all.',
    'Put them in order: the car you want most goes first.',
    'Win more than one and you get the one highest on your list.',
    'If a seller accepts a lower car first, you get 24 hours to choose.',
  ];
}
