import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../spin/damage_sheet.dart';
import '../spin/demo_spin.dart';
import '../spin/severity_colors.dart';
import '../spin/spin_image.dart';
import '../spin/spin_viewer.dart';

/// Shows the 360° viewer with the bundled demo car, and its damage points as
/// a list. Reached from the buyer's home until real listings exist.
class SpinPreviewPage extends StatelessWidget {
  const SpinPreviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('360° preview')),
      body: ListView(
        padding: AppSpacing.screen,
        children: [
          SpinViewer(
            frames: [for (final path in DemoSpin.frames) spinImage(path)],
            hotspots: DemoSpin.hotspots,
          ),
          AppSpacing.gapXl,
          Text('Inspection findings', style: theme.textTheme.titleMedium),
          AppSpacing.gapXs,
          Text(
            'Tap a dot on the car, or a finding below.',
            style: theme.textTheme.bodySmall,
          ),
          AppSpacing.gapMd,
          for (final hotspot in DemoSpin.hotspots)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Card(
                child: ListTile(
                  leading: CircleAvatar(
                    radius: 8,
                    backgroundColor: severityColor(context, hotspot.severity),
                  ),
                  title: Text(hotspot.title),
                  subtitle: Text(hotspot.severity.label),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showDamageSheet(
                    context,
                    hotspot,
                    closeUp: hotspot.closeUpUrl == null
                        ? null
                        : spinImage(hotspot.closeUpUrl!),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
