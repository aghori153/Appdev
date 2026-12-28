import 'package:flutter/material.dart';

import '../di/injection.dart';
import '../prefs/app_prefs.dart';
import '../theme/app_spacing.dart';

/// A tip shown the first time a member reaches a screen ("Drag to turn the
/// car"), with a Got it button. Once dismissed it never comes back on this
/// phone. Inline rather than an overlay, so it never hides what it explains
/// and screen readers reach it in order.
class OneTimeTip extends StatefulWidget {
  const OneTimeTip({
    super.key,
    required this.id,
    required this.icon,
    required this.text,
    this.padding = EdgeInsets.zero,
  });

  /// Remembers this tip as seen.
  final String id;
  final IconData icon;
  final String text;
  final EdgeInsets padding;

  @override
  State<OneTimeTip> createState() => _OneTimeTipState();
}

class _OneTimeTipState extends State<OneTimeTip> {
  AppPrefs? get _prefs => sl.isRegistered<AppPrefs>() ? sl<AppPrefs>() : null;

  late bool _visible = !(_prefs?.seenTip(widget.id) ?? true);

  void _dismiss() {
    setState(() => _visible = false);
    _prefs?.markTipSeen(widget.id);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      child: !_visible
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: widget.padding,
              child: Container(
                key: Key('tip-${widget.id}'),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.xs,
                  AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: AppRadius.card,
                ),
                child: Row(
                  children: [
                    Icon(widget.icon, color: scheme.onPrimaryContainer),
                    AppSpacing.gapMd,
                    Expanded(
                      child: Text(
                        widget.text,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                    TextButton(
                      key: Key('tip-${widget.id}-ok'),
                      onPressed: _dismiss,
                      child: const Text('Got it'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
