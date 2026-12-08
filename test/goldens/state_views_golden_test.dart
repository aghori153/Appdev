import 'package:alchemist/alchemist.dart';
import 'package:bidcar/core/theme/app_theme.dart';
import 'package:bidcar/core/widgets/bidcar_logo.dart';
import 'package:bidcar/core/widgets/empty_view.dart';
import 'package:bidcar/core/widgets/error_view.dart';
import 'package:bidcar/core/widgets/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Phone-sized frame with the app's background colour.
Widget _screen(ThemeData theme, Widget child) {
  return Theme(
    data: theme,
    child: Builder(
      builder: (context) => ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: SizedBox(width: 360, height: 420, child: child),
      ),
    ),
  );
}

void main() {
  for (final (name, theme) in [
    ('light', AppTheme.light),
    ('dark', AppTheme.dark),
  ]) {
    group('$name theme', () {
      goldenTest(
        'shared state widgets',
        fileName: 'state_views_$name',
        // The skeleton is frozen, so one pump is enough.
        pumpBeforeTest: pumpOnce,
        builder: () => GoldenTestGroup(
          columns: 2,
          children: [
            GoldenTestScenario(
              name: 'empty',
              child: _screen(
                theme,
                EmptyView(
                  icon: Icons.directions_car_outlined,
                  title: 'No cars listed yet',
                  message: 'Inspected cars will appear here.',
                  actionLabel: 'Refresh',
                  onAction: () {},
                ),
              ),
            ),
            GoldenTestScenario(
              name: 'error',
              child: _screen(
                theme,
                ErrorView(message: 'Check your connection.', onRetry: () {}),
              ),
            ),
            GoldenTestScenario(
              name: 'loading skeleton',
              child: _screen(
                theme,
                const ListingListSkeleton(itemCount: 2, animate: false),
              ),
            ),
            GoldenTestScenario(
              name: 'logo',
              child: _screen(theme, const Center(child: BidCarLogo())),
            ),
          ],
        ),
      );
    });
  }
}
