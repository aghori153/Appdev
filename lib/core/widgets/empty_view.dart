import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import 'illustration.dart';
import 'state_message.dart';

/// Shown when a screen loaded fine but has nothing to show, for example no
/// listings match the filters.
class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    required this.title,
    this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
    this.illustration,
  });

  final String title;
  final String? message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// A friendly picture above the text, in place of the icon.
  final Illustration? illustration;

  @override
  Widget build(BuildContext context) {
    final picture = illustration;
    if (picture != null) {
      final theme = Theme.of(context);
      return Center(
        child: SingleChildScrollView(
          padding: AppSpacing.screen,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IllustrationImage(picture),
              AppSpacing.gapLg,
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              if (message != null) ...[
                AppSpacing.gapSm,
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
              if (actionLabel != null && onAction != null) ...[
                AppSpacing.gapLg,
                FilledButton(onPressed: onAction, child: Text(actionLabel!)),
              ],
            ],
          ),
        ),
      );
    }
    return StateMessage(
      icon: icon,
      title: title,
      message: message,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }
}
