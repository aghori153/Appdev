import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:locker_booking/core/theme/app_theme.dart';
import 'package:locker_booking/features/auth/domain/entities/app_user.dart';
import 'package:locker_booking/features/lockers/domain/repositories/locker_repository.dart';
import 'package:locker_booking/features/lockers/presentation/pages/lockers_page.dart';
import 'package:locker_booking/features/lockers/presentation/widgets/locker_card.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/test_lockers.dart';

void main() {
  testWidgets('loaded list shows the three locker states', (tester) async {
    final repository = MockLockerRepository();
    when(() => repository.watchLockers()).thenAnswer(
      (_) => Stream.value([availableLocker, myLocker, takenLocker]),
    );

    await tester.pumpWidget(
      RepositoryProvider<LockerRepository>.value(
        value: repository,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const LockersPage(
            user: AppUser(id: 'bob', email: 'bob@iba.edu.pk'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LockerCard), findsNWidgets(3));
    expect(find.text('Available'), findsOneWidget);
    expect(find.text('Booked by you'), findsOneWidget);
    expect(find.text('Booked by someone else'), findsOneWidget);
    expect(find.text('Book'), findsOneWidget);
    expect(find.text('Release'), findsOneWidget);

    await expectLater(
      find.byType(LockersPage),
      matchesGoldenFile('goldens/lockers_loaded.png'),
    );
  });
}
