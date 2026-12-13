import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/auth_cubit.dart';

/// Avatar in the app bar. Opens a menu with the user's name, role and a log
/// out action.
class AccountButton extends StatelessWidget {
  const AccountButton({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AuthCubit>().state;
    if (state is! Authenticated) return const SizedBox.shrink();
    final user = state.user;
    final theme = Theme.of(context);

    return PopupMenuButton<_AccountAction>(
      key: const Key('account-button'),
      tooltip: 'Account',
      position: PopupMenuPosition.under,
      onSelected: (action) {
        if (action == _AccountAction.logOut) {
          context.read<AuthCubit>().signOut();
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(user.name, style: theme.textTheme.titleSmall),
              Text(
                '${user.role.label} · ${user.email}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          key: Key('account-logout'),
          value: _AccountAction.logOut,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.logout_rounded),
            title: Text('Log out'),
          ),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: CircleAvatar(
          radius: 18,
          backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.12),
          child: Text(
            user.initial,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ),
      ),
    );
  }
}

enum _AccountAction { logOut }
