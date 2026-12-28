import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';

/// "6d 4h left" with a timer icon: how long until bidding closes. Turns
/// amber in the last day and red in the last hour, like the countdowns on
/// other marketplace apps.
///
/// It redraws every 30 seconds. The timer lives in the State: started in
/// initState, cancelled in dispose, so it never calls setState on a widget
/// that has gone.
class WindowCountdown extends StatefulWidget {
  const WindowCountdown({
    super.key,
    required this.endsAt,
    this.onImage = false,
  });

  final DateTime endsAt;

  /// Drawn over a photo: white on a dark pill.
  final bool onImage;

  @override
  State<WindowCountdown> createState() => _WindowCountdownState();
}

class _WindowCountdownState extends State<WindowCountdown> {
  static const _tick = Duration(seconds: 30);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(_tick, (_) {
      if (mounted) setState(() {});
      // Once closed there is nothing left to count.
      if (!widget.endsAt.isAfter(appClock.now())) _timer?.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final left = widget.endsAt.difference(appClock.now());
    final palette = AppPalette.of(context);
    final colour = left <= Duration.zero
        ? theme.colorScheme.outline
        : left < const Duration(hours: 1)
        ? theme.colorScheme.error
        : left < const Duration(days: 1)
        ? palette.warning
        : (widget.onImage ? Colors.white : theme.colorScheme.onSurfaceVariant);
    final text = left <= Duration.zero
        ? 'Bidding closed'
        : Formatters.timeLeft(left);

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          left <= Duration.zero
              ? Icons.timer_off_outlined
              : Icons.timer_outlined,
          size: 14,
          color: widget.onImage && left > const Duration(days: 1)
              ? Colors.white
              : colour,
        ),
        const SizedBox(width: AppSpacing.xs),
        // Shrinks with an ellipsis in a narrow row rather than overflowing.
        Flexible(
          child: Text(
            text,
            key: const Key('window-countdown'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: widget.onImage && left > const Duration(days: 1)
                  ? Colors.white
                  : colour,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );

    return Semantics(
      label: left <= Duration.zero
          ? 'Bidding closed'
          : 'Bidding closes in ${text.replaceAll(' left', '')}',
      excludeSemantics: true,
      child: widget.onImage
          ? DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xxs,
                ),
                child: content,
              ),
            )
          : content,
    );
  }
}

/// The asking price, with the old one struck through and a "Price lowered"
/// tag when the seller dropped it on renewal.
class AskingPrice extends StatelessWidget {
  const AskingPrice({
    super.key,
    required this.askingPrice,
    this.previousAskingPrice,
    this.style,
    this.short = true,
  });

  final int askingPrice;
  final int? previousAskingPrice;
  final TextStyle? style;

  /// "Rs 52 lakh" rather than "Rs 52,00,000".
  final bool short;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    String fmt(int v) => short ? Formatters.pkrShort(v) : Formatters.pkr(v);
    final lowered =
        previousAskingPrice != null && previousAskingPrice! > askingPrice;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xxs,
      children: [
        Text(fmt(askingPrice), style: style),
        if (lowered) ...[
          Text(
            fmt(previousAskingPrice!),
            key: const Key('previous-price'),
            style: theme.textTheme.bodySmall?.copyWith(
              decoration: TextDecoration.lineThrough,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xs,
              vertical: AppSpacing.xxs,
            ),
            decoration: BoxDecoration(
              color: AppPalette.of(context).success.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.trending_down_rounded,
                  size: 14,
                  color: AppPalette.of(context).success,
                ),
                const SizedBox(width: AppSpacing.xxs),
                Text(
                  'Price lowered',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppPalette.of(context).success,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
