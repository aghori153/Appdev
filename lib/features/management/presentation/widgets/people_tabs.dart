import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/domain/entities/user_role.dart';
import '../../domain/usecases/management_usecases.dart';
import '../cubit/management_cubits.dart';
import 'add_inspector_sheet.dart';
import 'manager_dialogs.dart';

class AddInspectorButton extends StatelessWidget {
  const AddInspectorButton({super.key});

  @override
  Widget build(BuildContext context) => FloatingActionButton.extended(
    key: const Key('add-inspector'),
    onPressed: () => showAddInspectorSheet(context),
    icon: const Icon(Icons.person_add_alt_1_rounded),
    label: const Text('Add inspector'),
  );
}

class InspectorsTab extends StatelessWidget {
  const InspectorsTab({super.key});

  @override
  Widget build(BuildContext context) => const _PeopleList(
    empty: EmptyView(
      icon: Icons.badge_outlined,
      title: 'No inspectors yet',
      message: 'Add one and hand them the login to start inspecting cars.',
    ),
  );
}

/// Members have their own cubit: nothing outside this tab needs them.
class MembersTab extends StatelessWidget {
  const MembersTab({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) =>
        PeopleCubit(watchPeople: sl<WatchPeople>(), role: UserRole.user)
          ..start(),
    child: const _PeopleList(
      searchable: true,
      empty: EmptyView(
        icon: Icons.group_outlined,
        title: 'No members yet',
        message: 'Everyone who signs up will appear here.',
      ),
    ),
  );
}

class _PeopleList extends StatefulWidget {
  const _PeopleList({required this.empty, this.searchable = false});

  final Widget empty;
  final bool searchable;

  @override
  State<_PeopleList> createState() => _PeopleListState();
}

class _PeopleListState extends State<_PeopleList> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final state = context.watch<PeopleCubit>().state;
    if (state.error != null) {
      return ErrorView(
        message: state.error!,
        onRetry: context.read<PeopleCubit>().start,
      );
    }
    final all = state.people;
    if (all == null) return const LoadingView();
    if (all.isEmpty) return widget.empty;
    final q = _query.trim().toLowerCase();
    final people = [
      for (final p in all)
        if (p.name.toLowerCase().contains(q) ||
            p.email.toLowerCase().contains(q))
          p,
    ];
    return Column(
      children: [
        if (widget.searchable)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              0,
            ),
            child: TextField(
              key: const Key('people-search'),
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'Name or email',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
        Expanded(
          child: people.isEmpty
              ? const EmptyView(
                  icon: Icons.search_off_rounded,
                  title: 'No one matches',
                )
              : ListView.separated(
                  // Room at the bottom for the "Add inspector" button.
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    96,
                  ),
                  itemCount: people.length,
                  separatorBuilder: (_, _) => AppSpacing.gapSm,
                  itemBuilder: (_, i) => PersonCard(person: people[i]),
                ),
        ),
      ],
    );
  }
}

/// One inspector or member, with the button to stop or restore them.
class PersonCard extends StatelessWidget {
  const PersonCard({super.key, required this.person});

  final AppUser person;

  bool get _staff => person.role == UserRole.inspector;

  Future<void> _stop(BuildContext context) async {
    final actions = context.read<ManagerActionsCubit>();
    if (_staff) {
      final sure = await confirm(
        context,
        title: 'Deactivate ${person.name}?',
        message:
            "They'll be locked out straight away, and cars they haven't "
            'finished go back to the queue. You can reactivate them later.',
        action: 'Deactivate',
      );
      if (sure) await actions.suspend(person);
      return;
    }
    final reason = await askReason(
      context,
      title: 'Suspend ${person.name}?',
      message:
          "They won't be able to buy or sell until you restore them. "
          'They will see the reason.',
      action: 'Suspend',
    );
    if (reason != null) await actions.suspend(person, reason: reason);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(context);
    final busy = context.watch<ManagerActionsCubit>().state.busyId != null;
    final (status, colour) = person.suspended
        ? (_staff ? 'Deactivated' : 'Suspended', theme.colorScheme.error)
        : person.mustChangePassword
        ? ("Hasn't logged in yet", palette.warning)
        : ('Active', palette.success);
    return Card(
      key: Key('person-${person.uid}'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            CircleAvatar(child: Text(person.initial)),
            AppSpacing.gapMd,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(person.name, style: theme.textTheme.titleSmall),
                  Text(person.email, style: theme.textTheme.bodySmall),
                  Text(
                    status,
                    style: theme.textTheme.labelSmall?.copyWith(color: colour),
                  ),
                  if (person.suspended && person.suspendedReason != null)
                    Text(
                      person.suspendedReason!,
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            AppSpacing.gapSm,
            TextButton(
              key: Key('toggle-${person.uid}'),
              onPressed: busy
                  ? null
                  : person.suspended
                  ? () => context.read<ManagerActionsCubit>().restore(person)
                  : () => _stop(context),
              child: Text(
                person.suspended
                    ? (_staff ? 'Reactivate' : 'Restore')
                    : (_staff ? 'Deactivate' : 'Suspend'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
