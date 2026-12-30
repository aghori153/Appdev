import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../inspection/domain/entities/inspection_request.dart';
import '../../../inspection/presentation/cubit/requests_cubit.dart';
import '../../../inspection/presentation/widgets/request_card.dart';
import '../cubit/management_cubits.dart';
import 'manager_dialogs.dart';

/// Every unfinished inspection, longest wait first, with who has it.
class InspectionsTab extends StatelessWidget {
  const InspectionsTab({super.key});

  Future<void> _assign(BuildContext context, InspectionRequest request) async {
    final actions = context.read<ManagerActionsCubit>();
    final inspectors = [
      for (final i in context.read<PeopleCubit>().state.people ?? <AppUser>[])
        if (!i.suspended && i.uid != request.inspectorId) i,
    ];
    final choice = await showModalBottomSheet<_Choice>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _AssignSheet(request: request, inspectors: inspectors),
    );
    if (choice == null || !context.mounted) return;
    // Someone may be photographing it right now.
    if (request.status == InspectionStatus.inProgress) {
      final sure = await confirm(
        context,
        title: 'Move this inspection?',
        message:
            '${request.inspectorName ?? 'The inspector'} has started it. '
            "They won't be able to publish it, and their photos stay on "
            'their phone.',
        action: 'Move it',
      );
      if (!sure) return;
    }
    await actions.assign(request.id, choice.inspector);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<RequestsCubit>().state;
    final busy = context.watch<ManagerActionsCubit>().state.busyId;
    return switch (state) {
      RequestsLoading() => const LoadingView(),
      RequestsFailure(:final message) => ErrorView(
        title: "Couldn't load inspections",
        message: message,
        onRetry: context.read<RequestsCubit>().start,
      ),
      RequestsLoaded(:final requests) when requests.isEmpty => const EmptyView(
        icon: Icons.assignment_turned_in_outlined,
        title: 'Nothing waiting',
        message: 'New inspection requests from members will appear here.',
      ),
      RequestsLoaded(:final requests) => ListView.separated(
        padding: AppSpacing.screen,
        itemCount: requests.length,
        separatorBuilder: (_, _) => AppSpacing.gapMd,
        itemBuilder: (context, i) {
          final r = requests[i];
          final name = r.inspectorName ?? 'an inspector';
          final held = r.inspectorId != null;
          return RequestCard(
            key: Key('inspection-${r.id}'),
            request: r,
            statusText: !held
                ? null
                : r.status == InspectionStatus.pending
                ? 'Assigned to $name'
                : '$name is inspecting',
            details: ['${r.sellerName} · ${r.car.phone}', r.car.address],
            action: FilledButton.tonal(
              key: Key('assign-${r.id}'),
              style: AppTheme.compactButton,
              onPressed: busy != null ? null : () => _assign(context, r),
              child: Text(held ? 'Reassign' : 'Assign'),
            ),
          );
        },
      ),
    };
  }
}

/// What was picked: an inspector, or null for "back to the queue". Wrapped
/// so that closing the sheet (no choice) is different from choosing null.
class _Choice {
  const _Choice(this.inspector);

  final AppUser? inspector;
}

class _AssignSheet extends StatelessWidget {
  const _AssignSheet({required this.request, required this.inspectors});

  final InspectionRequest request;
  final List<AppUser> inspectors;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Text(
                'Who inspects the ${request.car.title}?',
                style: theme.textTheme.titleMedium,
              ),
            ),
            AppSpacing.gapSm,
            if (inspectors.isEmpty)
              const Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Text(
                  'No other inspector is available. Add one in the '
                  'Inspectors tab.',
                ),
              ),
            for (final i in inspectors)
              ListTile(
                key: Key('pick-${i.uid}'),
                leading: CircleAvatar(child: Text(i.initial)),
                title: Text(i.name),
                subtitle: Text(
                  i.mustChangePassword ? "Hasn't logged in yet" : i.email,
                ),
                onTap: () => Navigator.pop(context, _Choice(i)),
              ),
            if (request.inspectorId != null)
              ListTile(
                key: const Key('pick-queue'),
                leading: const CircleAvatar(child: Icon(Icons.undo_rounded)),
                title: const Text('Back to the queue'),
                subtitle: const Text('Any inspector can take it'),
                onTap: () => Navigator.pop(context, const _Choice(null)),
              ),
          ],
        ),
      ),
    );
  }
}
