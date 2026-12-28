import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../listings/domain/entities/damage_hotspot.dart';
import '../cubit/inspection_capture_cubit.dart';
import '../widgets/capture_steps.dart';
import '../widgets/damage_marking_step.dart';
import '../widgets/guided_spin_capture.dart';

/// The inspector's guided inspection of one car.
class InspectionCapturePage extends StatelessWidget {
  const InspectionCapturePage({super.key, required this.requestId});

  final String requestId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<InspectionCaptureCubit>()..load(requestId),
      child: const _CaptureView(),
    );
  }
}

class _CaptureView extends StatelessWidget {
  const _CaptureView();

  /// Leaving keeps the photos (they're in the draft), so this only checks
  /// the inspector meant it.
  Future<void> _confirmLeave(BuildContext context) async {
    final navigator = Navigator.of(context);
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave this inspection?'),
        content: const Text(
          'Your photos are saved on this phone. Open the request again to '
          'carry on where you stopped.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep inspecting'),
          ),
          TextButton(
            key: const Key('confirm-leave'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (leave ?? false) navigator.pop();
  }

  Future<void> _confirmDiscard(BuildContext context) async {
    final cubit = context.read<InspectionCaptureCubit>();
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete all photos?'),
        content: const Text(
          'Every photo of this inspection will be deleted from the phone. '
          "This can't be undone.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('confirm-discard'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (discard ?? false) await cubit.discard();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<InspectionCaptureCubit, InspectionCaptureState>(
      builder: (context, state) {
        final capture = state.capture;
        final busy = state.status == CaptureStatus.publishing;
        // Ask before leaving with photos taken; never leave mid-upload.
        final canPop =
            !busy &&
            (capture.isEmpty || state.status == CaptureStatus.published);

        return PopScope(
          canPop: canPop,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && !busy) _confirmLeave(context);
          },
          child: _body(context, state),
        );
      },
    );
  }

  Widget _body(BuildContext context, InspectionCaptureState state) {
    final cubit = context.read<InspectionCaptureCubit>();
    final request = state.request;

    switch (state.status) {
      case CaptureStatus.loading:
        return const Scaffold(body: LoadingView());
      case CaptureStatus.loadFailure:
        return Scaffold(
          appBar: AppBar(),
          body: ErrorView(
            title: "Couldn't open the inspection",
            message: state.message ?? 'Something went wrong.',
            onRetry: () => cubit.load(state.capture.requestId),
          ),
        );
      case CaptureStatus.publishing:
        return Scaffold(
          body: PublishingView(
            done: state.uploadedCount,
            total: state.uploadTotal,
          ),
        );
      case CaptureStatus.published:
        return Scaffold(
          body: PublishedView(
            onViewListing: () =>
                context.go(AppRoutes.listing(request!.listingId)),
            onBackToQueue: () => context.go(AppRoutes.home),
          ),
        );
      case CaptureStatus.ready:
        break;
    }

    final capture = state.capture;

    // The spins take over the whole screen, held sideways.
    if (state.step == CaptureStep.exterior) {
      return Scaffold(
        body: GuidedSpinCapture(
          key: const ValueKey('exterior'),
          view: SpinView.exterior,
          photos: capture.exterior,
          onPhotoTaken: cubit.exteriorPhotoTaken,
          onUndo: cubit.undoExterior,
          onDone: cubit.next,
          onClose: () => Navigator.of(context).maybePop(),
        ),
      );
    }
    if (state.step == CaptureStep.interior) {
      return Scaffold(
        body: GuidedSpinCapture(
          key: const ValueKey('interior'),
          view: SpinView.interior,
          photos: capture.interior,
          onPhotoTaken: cubit.interiorPhotoTaken,
          onUndo: cubit.undoInterior,
          onDone: cubit.next,
          onClose: cubit.back,
          extraAction: TextButton(
            key: const Key('skip-interior'),
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: () async {
              if (capture.interior.isNotEmpty) await cubit.clearInterior();
              cubit.next();
            },
            child: Text(capture.interior.isEmpty ? 'Skip' : 'Clear & skip'),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(request?.car.title ?? 'Inspection'),
        actions: [
          PopupMenuButton<String>(
            key: const Key('capture-menu'),
            onSelected: (value) {
              if (value == 'discard') _confirmDiscard(context);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'discard', child: Text('Delete all photos')),
            ],
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CaptureStepBar(current: state.step),
          ),
        ),
      ),
      body: switch (state.step) {
        CaptureStep.photos => InteriorShotsStep(capture: capture),
        CaptureStep.damage => Column(
          children: [
            Expanded(child: DamageMarkingStep(capture: capture)),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    key: const Key('damage-continue'),
                    style: AppTheme.compactButton,
                    onPressed: cubit.next,
                    child: const Text('Continue'),
                  ),
                ),
              ),
            ),
          ],
        ),
        _ => ReviewStep(
          request: request!,
          capture: capture,
          error: state.message,
        ),
      },
    );
  }
}
