import 'package:bidcar/app/app.dart';
import 'package:bidcar/app/router/app_router.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('app opens on the listings screen', (tester) async {
    await tester.pumpWidget(const BidCarApp());
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('BidCar'), findsOneWidget);
    expect(find.text('No cars listed yet'), findsOneWidget);
  });

  testWidgets('unknown route shows the error view and goes home on retry', (
    tester,
  ) async {
    await tester.pumpWidget(
      BidCarApp(router: buildRouter(initialLocation: '/nowhere')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Page not found'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('No cars listed yet'), findsOneWidget);
  });
}
