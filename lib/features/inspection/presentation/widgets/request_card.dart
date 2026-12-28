import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/inspection_request.dart';

/// One inspection request, as a card. Members and inspectors see the same
/// card; [details] and [action] add what each of them needs.
class RequestCard extends StatelessWidget {
  const RequestCard({
    super.key,
    required this.request,
    this.statusText,
    this.details = const [],
    this.action,
    this.footer,
    this.onTap,
  });

  final InspectionRequest request;

  /// Replaces the status's own label ("You're inspecting this").
  final String? statusText;
  final List<String> details;
  final Widget? action;

  /// Full-width content under everything else (the listing's bidding
  /// status, for a published car).
  final Widget? footer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final car = request.car;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Wraps: with large text the status moves under the title.
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(car.title, style: theme.textTheme.titleMedium),
                  StatusChip(
                    status: request.status,
                    text: statusText ?? request.status.label,
                  ),
                ],
              ),
              AppSpacing.gapXs,
              Text(
                '${Formatters.pkr(car.askingPrice)} · '
                '${Formatters.km(car.mileageKm)} · ${car.city}',
                style: theme.textTheme.bodyMedium,
              ),
              for (final line in details) ...[
                AppSpacing.gapXs,
                Text(line, style: theme.textTheme.bodySmall),
              ],
              AppSpacing.gapXs,
              Text(
                'Requested ${Formatters.date(request.createdAt)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppPalette.of(context).mutedText,
                ),
              ),
              if (action != null) ...[
                AppSpacing.gapMd,
                Align(alignment: Alignment.centerRight, child: action),
              ],
              if (footer != null) ...[AppSpacing.gapMd, footer!],
            ],
          ),
        ),
      ),
    );
  }
}

/// A small coloured label for a request's status.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status, required this.text});

  final InspectionStatus status;
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final color = switch (status) {
      InspectionStatus.pending => palette.warning,
      InspectionStatus.inProgress => Theme.of(context).colorScheme.primary,
      InspectionStatus.published => palette.success,
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.sm)),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}
