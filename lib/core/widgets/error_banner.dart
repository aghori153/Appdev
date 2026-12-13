import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';

/// Inline error shown above a form's submit button, e.g. a wrong password.
class ErrorBanner extends StatelessWidget {
  const ErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final error = theme.colorScheme.error;

    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('error-banner'),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: error.withValues(alpha: 0.1),
          borderRadius: AppRadius.input,
          border: Border.all(color: error.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline_rounded, color: error, size: 20),
            AppSpacing.gapSm,
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(color: error),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
