import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/error_banner.dart';
import '../../domain/entities/inspection_capture.dart';
import '../../domain/entities/inspection_request.dart';
import '../cubit/inspection_capture_cubit.dart';
import '../pages/single_shot_camera_page.dart';

/// Chips for jumping between steps.
class CaptureStepBar extends StatelessWidget {
  const CaptureStepBar({super.key, required this.current});

  final CaptureStep current;

  @override
  Widget build(BuildContext context) {
    // A scrolling Row rather than a ListView: only five chips, and a Row
    // builds them all, so every step can be found and tapped.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Row(
        children: [
          for (final step in CaptureStep.values)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: ChoiceChip(
                key: Key('step-${step.name}'),
                label: Text('${step.index + 1}. ${step.label}'),
                selected: step == current,
                onSelected: (_) =>
                    context.read<InspectionCaptureCubit>().goTo(step),
              ),
            ),
        ],
      ),
    );
  }
}

/// Step 3: the eight labelled interior shots.
class InteriorShotsStep extends StatelessWidget {
  const InteriorShotsStep({super.key, required this.capture});

  final InspectionCapture capture;

  static const _hints = {
    InteriorShot.dashboard: 'From the back seat, whole dashboard in frame',
    InteriorShot.odometer: 'Engine on, so the mileage is lit and readable',
    InteriorShot.infotainment: 'Screen switched on',
    InteriorShot.frontSeats: 'From the rear door, both front seats',
    InteriorShot.rearSeats: 'From the front door, the whole back seat',
    InteriorShot.roofLining: 'Point up: sagging or stains show here',
    InteriorShot.boot: 'Boot open, floor and spare wheel well',
    InteriorShot.engineBay: 'Bonnet open, from the front',
  };

  Future<void> _take(BuildContext context, InteriorShot shot) async {
    final cubit = context.read<InspectionCaptureCubit>();
    final path = await SingleShotCameraPage.open(
      context,
      title: shot.label,
      hint: _hints[shot],
    );
    if (path != null) await cubit.shotTaken(shot, path);
  }

  @override
  Widget build(BuildContext context) {
    final taken = capture.shots.length;
    return Column(
      children: [
        Expanded(
          child: GridView.count(
            padding: AppSpacing.screen,
            crossAxisCount: 2,
            mainAxisSpacing: AppSpacing.md,
            crossAxisSpacing: AppSpacing.md,
            childAspectRatio: 4 / 3,
            children: [
              for (final shot in InteriorShot.values)
                _ShotTile(
                  shot: shot,
                  path: capture.shots[shot],
                  onTap: () => _take(context, shot),
                  onRemove: () =>
                      context.read<InspectionCaptureCubit>().removeShot(shot),
                ),
            ],
          ),
        ),
        _BottomBar(
          caption: '$taken of ${InteriorShot.values.length} photos',
          action: 'Continue',
          onPressed: context.read<InspectionCaptureCubit>().next,
        ),
      ],
    );
  }
}

class _ShotTile extends StatelessWidget {
  const _ShotTile({
    required this.shot,
    required this.path,
    required this.onTap,
    required this.onRemove,
  });

  final InteriorShot shot;
  final String? path;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final path = this.path;
    return Material(
      color: scheme.surfaceContainerHighest,
      borderRadius: AppRadius.card,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('shot-${shot.name}'),
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (path != null)
              Image.file(
                File(path),
                fit: BoxFit.cover,
                cacheWidth: 400,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              )
            else
              Icon(Icons.add_a_photo_outlined, color: scheme.primary),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                color: path != null ? Colors.black54 : null,
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Text(
                  shot.label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: path != null ? Colors.white : scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            if (path != null)
              Positioned(
                top: AppSpacing.xs,
                right: AppSpacing.xs,
                child: IconButton.filled(
                  tooltip: 'Remove ${shot.label}',
                  style: IconButton.styleFrom(backgroundColor: Colors.black54),
                  iconSize: 18,
                  onPressed: onRemove,
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Step 5: a checklist, then publish.
class ReviewStep extends StatelessWidget {
  const ReviewStep({
    super.key,
    required this.request,
    required this.capture,
    this.error,
  });

  final InspectionRequest request;
  final InspectionCapture capture;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final car = request.car;
    final cubit = context.read<InspectionCaptureCubit>();
    final interiorText = capture.interior.isEmpty
        ? 'Skipped'
        : '${capture.interior.length} of ${CaptureSpec.interiorFrames}';
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: AppSpacing.screen,
            children: [
              if (error != null) ...[
                ErrorBanner(message: error!),
                AppSpacing.gapMd,
              ],
              Text(car.title, style: theme.textTheme.titleLarge),
              Text(
                '${Formatters.pkr(car.askingPrice)} · '
                '${Formatters.km(car.mileageKm)} · ${car.city}',
                style: theme.textTheme.bodyMedium,
              ),
              AppSpacing.gapLg,
              _CheckRow(
                label: 'Exterior spin',
                value:
                    '${capture.exterior.length} of '
                    '${CaptureSpec.exteriorFrames}',
                ok: capture.exteriorComplete,
                required: true,
                onTap: () => cubit.goTo(CaptureStep.exterior),
              ),
              _CheckRow(
                label: 'Interior spin',
                value: interiorText,
                ok: capture.interior.isEmpty || capture.interiorComplete,
                onTap: () => cubit.goTo(CaptureStep.interior),
              ),
              _CheckRow(
                label: 'Interior photos',
                value:
                    '${capture.shots.length} of '
                    '${InteriorShot.values.length}',
                ok: capture.shots.length == InteriorShot.values.length,
                onTap: () => cubit.goTo(CaptureStep.photos),
              ),
              _CheckRow(
                label: 'Damage marked',
                value: '${capture.damage.length}',
                ok: true,
                onTap: () => cubit.goTo(CaptureStep.damage),
              ),
              if (capture.uploaded.isNotEmpty) ...[
                AppSpacing.gapMd,
                Text(
                  '${capture.uploaded.length} photos already uploaded; '
                  'publishing sends only the rest.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
        _BottomBar(
          caption: capture.readyToPublish
              ? '${capture.photos.length} photos to upload'
              : 'Finish the exterior spin to publish',
          action: 'Publish listing',
          buttonKey: const Key('publish'),
          onPressed: capture.readyToPublish ? cubit.publish : null,
        ),
      ],
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.label,
    required this.value,
    required this.ok,
    required this.onTap,
    this.required = false,
  });

  final String label;
  final String value;
  final bool ok;
  final bool required;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final color = ok
        ? palette.success
        : (required ? Theme.of(context).colorScheme.error : palette.warning);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: Icon(
        ok ? Icons.check_circle : Icons.radio_button_unchecked,
        color: color,
      ),
      title: Text(label),
      trailing: Text(value),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.caption,
    required this.action,
    required this.onPressed,
    this.buttonKey,
  });

  final String caption;
  final String action;
  final VoidCallback? onPressed;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                caption,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            FilledButton(
              key: buttonKey,
              style: AppTheme.compactButton,
              onPressed: onPressed,
              child: Text(action),
            ),
          ],
        ),
      ),
    );
  }
}

/// While the photos upload.
class PublishingView extends StatelessWidget {
  const PublishingView({super.key, required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: AppSpacing.screen,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_upload_outlined,
              size: 48,
              color: theme.colorScheme.primary,
            ),
            AppSpacing.gapLg,
            Text('Uploading photos', style: theme.textTheme.titleMedium),
            AppSpacing.gapSm,
            Text('$done of $total', key: const Key('upload-count')),
            AppSpacing.gapLg,
            LinearProgressIndicator(
              value: total == 0 ? null : done / total,
              minHeight: 8,
              borderRadius: const BorderRadius.all(Radius.circular(4)),
            ),
            AppSpacing.gapLg,
            Text(
              'Keep BidCar open until this finishes.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// The listing is live.
class PublishedView extends StatelessWidget {
  const PublishedView({
    super.key,
    required this.onViewListing,
    required this.onBackToQueue,
  });

  final VoidCallback onViewListing;
  final VoidCallback onBackToQueue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: AppSpacing.screen,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.verified,
              size: 56,
              color: AppPalette.of(context).success,
            ),
            AppSpacing.gapLg,
            Text('Listing is live', style: theme.textTheme.titleLarge),
            AppSpacing.gapSm,
            const Text(
              'Buyers can now spin the car, see the damage and make offers.',
              textAlign: TextAlign.center,
            ),
            AppSpacing.gapXl,
            FilledButton(
              key: const Key('view-listing'),
              onPressed: onViewListing,
              child: const Text('View listing'),
            ),
            TextButton(
              onPressed: onBackToQueue,
              child: const Text('Back to queue'),
            ),
          ],
        ),
      ),
    );
  }
}
