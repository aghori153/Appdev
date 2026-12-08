import 'package:bidcar/core/theme/app_theme.dart';
import 'package:bidcar/core/widgets/empty_view.dart';
import 'package:bidcar/core/widgets/error_view.dart';
import 'package:bidcar/core/widgets/loading_view.dart';
import 'package:bidcar/core/widgets/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

void main() {
  group('EmptyView', () {
    testWidgets('shows title and message', (tester) async {
      await tester.pumpThemed(
        const EmptyView(title: 'No cars yet', message: 'Check back soon.'),
      );

      expect(find.text('No cars yet'), findsOneWidget);
      expect(find.text('Check back soon.'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('action button calls onAction', (tester) async {
      var taps = 0;
      await tester.pumpThemed(
        EmptyView(
          title: 'No results',
          actionLabel: 'Clear filters',
          onAction: () => taps++,
        ),
      );

      await tester.tap(find.text('Clear filters'));
      expect(taps, 1);
    });
  });

  group('ErrorView', () {
    testWidgets('shows the default title and the message', (tester) async {
      await tester.pumpThemed(const ErrorView(message: 'Network down'));

      expect(find.text('Something went wrong'), findsOneWidget);
      expect(find.text('Network down'), findsOneWidget);
    });

    testWidgets('hides the retry button without onRetry', (tester) async {
      await tester.pumpThemed(const ErrorView(message: 'Network down'));
      expect(find.text('Try again'), findsNothing);
    });

    testWidgets('retry button calls onRetry', (tester) async {
      var retries = 0;
      await tester.pumpThemed(
        ErrorView(message: 'Network down', onRetry: () => retries++),
      );

      await tester.tap(find.text('Try again'));
      expect(retries, 1);
    });

    testWidgets('uses the error colour for its icon', (tester) async {
      await tester.pumpThemed(const ErrorView(message: 'x'));
      final icon = tester.widget<Icon>(
        find.byIcon(Icons.error_outline_rounded),
      );
      expect(icon.color, AppTheme.light.colorScheme.error);
    });
  });

  group('LoadingView', () {
    testWidgets('shows a spinner and the optional message', (tester) async {
      await tester.pumpThemed(const LoadingView(message: 'Signing in...'));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Signing in...'), findsOneWidget);
    });
  });

  group('ListingListSkeleton', () {
    testWidgets('renders the requested number of card placeholders', (
      tester,
    ) async {
      // Phone-sized screen, so both cards fit and the list builds them.
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpThemed(const ListingListSkeleton(itemCount: 2));

      expect(find.byType(ListingCardSkeleton), findsNWidgets(2));
    });
  });
}
