import 'package:flutter/material.dart';
import 'package:photo_view/photo_view.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../domain/entities/damage_hotspot.dart';
import 'severity_colors.dart';

/// Opens the bottom sheet for a tapped damage point.
Future<void> showDamageSheet(
  BuildContext context,
  DamageHotspot hotspot, {
  ImageProvider? closeUp,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => DamageSheet(hotspot: hotspot, closeUp: closeUp),
  );
}

/// The inspector's note for one damage point, with a zoomable close-up.
class DamageSheet extends StatelessWidget {
  const DamageSheet({super.key, required this.hotspot, this.closeUp});

  final DamageHotspot hotspot;
  final ImageProvider? closeUp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = severityColor(context, hotspot.severity);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          0,
          AppSpacing.xl,
          AppSpacing.xl,
        ),
        child: Column(
          key: const Key('damage-sheet'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Text(
                    hotspot.severity.label,
                    style: theme.textTheme.labelMedium?.copyWith(color: color),
                  ),
                ),
                AppSpacing.gapSm,
                Expanded(
                  child: Text(hotspot.title, style: theme.textTheme.titleLarge),
                ),
              ],
            ),
            AppSpacing.gapMd,
            Text(hotspot.note, style: theme.textTheme.bodyMedium),
            if (closeUp != null) ...[
              AppSpacing.gapLg,
              ClipRRect(
                borderRadius: AppRadius.card,
                child: SizedBox(
                  height: 240,
                  child: PhotoView(
                    imageProvider: closeUp,
                    minScale: PhotoViewComputedScale.covered,
                    maxScale: PhotoViewComputedScale.covered * 4,
                    backgroundDecoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                    ),
                  ),
                ),
              ),
              AppSpacing.gapXs,
              Text('Pinch to zoom', style: theme.textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}
