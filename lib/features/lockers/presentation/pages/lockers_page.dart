import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/widgets/status_message.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../domain/repositories/locker_repository.dart';
import '../../domain/usecases/add_lockers.dart';
import '../../domain/usecases/book_locker.dart';
import '../../domain/usecases/release_locker.dart';
import '../../domain/usecases/watch_lockers.dart';
import '../cubit/lockers_cubit.dart';
import '../cubit/lockers_state.dart';
import '../widgets/locker_card.dart';

class LockersPage extends StatelessWidget {
  const LockersPage({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final repository = context.read<LockerRepository>();

    return BlocProvider(
      create: (_) => LockersCubit(
        watchLockers: WatchLockers(repository),
        addLockers: AddLockers(repository),
        bookLocker: BookLocker(repository),
        releaseLocker: ReleaseLocker(repository),
      )..start(),
      child: LockersView(user: user),
    );
  }
}

class LockersView extends StatelessWidget {
  const LockersView({super.key, required this.user});

  final AppUser user;

  Future<void> _run(
    BuildContext context,
    Future<String?> action,
    String success,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final error = await action;
    showAppSnackBar(messenger, error ?? success);
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<LockersCubit>();

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConstants.appName),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => context.read<AuthCubit>().signOut(),
          ),
        ],
      ),
      body: BlocBuilder<LockersCubit, LockersState>(
        builder: (context, state) {
          return switch (state) {
            LockersLoading() =>
              const Center(child: CircularProgressIndicator()),
            LockersEmpty() => StatusMessage(
                icon: Icons.lock_outline,
                title: 'No lockers yet',
                message: 'Add the campus lockers to get started.',
                actionLabel: 'Add lockers',
                onAction: () =>
                    _run(context, cubit.addLockers(), 'Lockers added.'),
              ),
            LockersError(:final message) => StatusMessage(
                icon: Icons.cloud_off_outlined,
                title: 'Could not load lockers',
                message: message,
                actionLabel: 'Try again',
                onAction: cubit.start,
              ),
            LockersLoaded(:final lockers) => ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.md),
                itemCount: lockers.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, index) {
                  final locker = lockers[index];
                  return LockerCard(
                    locker: locker,
                    currentUserId: user.id,
                    onBook: () => _run(
                      context,
                      cubit.book(locker, user.id),
                      'Locker ${locker.number} is yours.',
                    ),
                    onRelease: () => _run(
                      context,
                      cubit.release(locker, user.id),
                      'Locker ${locker.number} released.',
                    ),
                  );
                },
              ),
          };
        },
      ),
    );
  }
}
