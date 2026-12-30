import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../domain/entities/user_role.dart';
import '../cubit/auth_cubit.dart';

/// All a suspended account can see: that it's suspended, and why. The
/// security rules refuse its writes too, so this page isn't the only lock.
class SuspendedPage extends StatelessWidget {
  const SuspendedPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = context.watch<AuthCubit>().state;
    final user = state is Authenticated ? state.user : null;
    final reason = user?.suspendedReason;
    final staff = user?.role == UserRole.inspector;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.block_rounded,
                  size: 56,
                  color: theme.colorScheme.error,
                ),
                AppSpacing.gapLg,
                Text(
                  staff
                      ? 'Your account is deactivated'
                      : 'Your account is suspended',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge,
                ),
                if (reason != null && reason.isNotEmpty) ...[
                  AppSpacing.gapSm,
                  Text(
                    'Reason: $reason',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge,
                  ),
                ],
                AppSpacing.gapSm,
                Text(
                  staff
                      ? 'Ask your manager if you think this is a mistake.'
                      : "You can't buy or sell for now. Your wallet and "
                            'deposits are kept as they are.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
                AppSpacing.gapXl,
                FilledButton(
                  key: const Key('suspended-logout'),
                  onPressed: () => context.read<AuthCubit>().signOut(),
                  child: const Text('Log out'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
