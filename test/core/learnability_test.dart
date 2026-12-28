import 'dart:io';

import 'package:bidcar/core/di/injection.dart';
import 'package:bidcar/core/prefs/app_prefs.dart';
import 'package:bidcar/core/theme/app_theme.dart';
import 'package:bidcar/core/widgets/empty_view.dart';
import 'package:bidcar/core/widgets/illustration.dart';
import 'package:bidcar/core/widgets/info_button.dart';
import 'package:bidcar/core/widgets/one_time_tip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppPrefs prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = AppPrefs(await SharedPreferences.getInstance());
    sl.registerSingleton(prefs);
  });
  tearDown(sl.reset);

  Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: child),
    ),
  );

  const tip = OneTimeTip(
    id: 'spin',
    icon: Icons.touch_app_outlined,
    text: 'Drag to turn the car.',
  );

  group('OneTimeTip', () {
    testWidgets('shows the first time and goes away for good', (tester) async {
      await pump(tester, tip);
      expect(find.text('Drag to turn the car.'), findsOneWidget);

      await tester.tap(find.byKey(const Key('tip-spin-ok')));
      await tester.pumpAndSettle();
      expect(find.text('Drag to turn the car.'), findsNothing);
      expect(prefs.seenTip('spin'), isTrue);

      // A fresh screen later: still gone.
      await pump(tester, const SizedBox());
      await pump(tester, tip);
      expect(find.text('Drag to turn the car.'), findsNothing);
    });

    testWidgets('each tip is remembered on its own', (tester) async {
      await prefs.markTipSeen('search');
      await pump(tester, tip);
      expect(find.byKey(const Key('tip-spin')), findsOneWidget);
    });
  });

  testWidgets("InfoButton explains in a sheet, with a What's this label", (
    tester,
  ) async {
    await pump(
      tester,
      const InfoButton(title: Explain.depositTitle, points: Explain.deposit),
    );
    expect(find.byTooltip("What's this? How deposits work"), findsOneWidget);

    await tester.tap(find.byType(InfoButton));
    await tester.pumpAndSettle();

    expect(find.text('How deposits work'), findsOneWidget);
    expect(find.textContaining('comes back'), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(find.text('How deposits work'), findsNothing);
  });

  testWidgets('an empty state can show an illustration, hidden from readers', (
    tester,
  ) async {
    await pump(
      tester,
      const EmptyView(
        illustration: Illustration.emptyOffers,
        title: 'No offers yet',
        message: 'Find a car you like.',
      ),
    );

    expect(find.byType(IllustrationImage), findsOneWidget);
    expect(find.text('No offers yet'), findsOneWidget);
    final semantics = tester.getSemantics(find.byType(IllustrationImage));
    expect(semantics.label, isEmpty);
  });

  test('every illustration has its picture in assets/illustrations', () {
    for (final i in Illustration.values) {
      expect(File(i.asset).existsSync(), isTrue, reason: i.asset);
    }
  });
}
