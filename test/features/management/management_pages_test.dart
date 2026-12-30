import 'package:bidcar/app/app.dart';
import 'package:bidcar/app/router/app_router.dart';
import 'package:bidcar/core/di/injection.dart';
import 'package:bidcar/features/auth/domain/entities/app_user.dart';
import 'package:bidcar/features/auth/domain/entities/user_role.dart';
import 'package:bidcar/features/auth/domain/usecases/change_password.dart';
import 'package:bidcar/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:bidcar/features/auth/presentation/cubit/change_password_cubit.dart';
import 'package:bidcar/features/inspection/domain/entities/inspection_request.dart';
import 'package:bidcar/features/inspection/domain/usecases/inspection_usecases.dart';
import 'package:bidcar/features/listings/domain/usecases/listing_usecases.dart';
import 'package:bidcar/features/listings/presentation/bloc/listings_bloc.dart';
import 'package:bidcar/features/management/domain/password_generator.dart';
import 'package:bidcar/features/management/domain/usecases/management_usecases.dart';
import 'package:bidcar/features/management/presentation/cubit/management_cubits.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/inspection_fakes.dart';
import '../../helpers/mock_cubits.dart';
import '../../helpers/mocks.dart';
import '../../helpers/test_listings.dart';

void main() {
  late MockManagementRepository management;
  late MockAuthRepository authRepository;

  setUpAll(() => registerFallbackValue(UserRole.user));

  setUp(() {
    management = MockManagementRepository();
    authRepository = MockAuthRepository();
    final inspections = MockInspectionRepository();
    final listings = MockListingsRepository();
    when(inspections.watchQueue).thenAnswer(
      (_) => Stream.value(
        Right([
          testRequest(id: 'waiting'),
          testRequest(
            id: 'started',
            status: InspectionStatus.inProgress,
            inspectorId: TestUsers.inspector.uid,
            inspectorName: TestUsers.inspector.name,
          ),
        ]),
      ),
    );
    when(listings.watchLiveListings)
        .thenAnswer((_) => Stream.value(Right([testListing()])));
    when(() => management.watchPeople(UserRole.inspector)).thenAnswer(
      (_) => Stream.value(
        const Right([TestUsers.inspector, TestUsers.newInspector]),
      ),
    );
    when(() => management.watchPeople(UserRole.user)).thenAnswer(
      (_) => Stream.value(const Right([TestUsers.member, TestUsers.suspended])),
    );
    when(
      () => management.setSuspended(
        uid: any(named: 'uid'),
        suspended: any(named: 'suspended'),
        reason: any(named: 'reason'),
      ),
    ).thenAnswer((_) async => const Right(unit));
    when(
      () => management.assign(
        requestId: any(named: 'requestId'),
        inspector: any(named: 'inspector'),
      ),
    ).thenAnswer((_) async => const Right(unit));
    when(
      () => management.takeDown(
        listingId: any(named: 'listingId'),
        reason: any(named: 'reason'),
      ),
    ).thenAnswer((_) async => const Right(unit));
    when(
      () => management.createInspector(
        managerId: any(named: 'managerId'),
        name: any(named: 'name'),
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) async => const Right(unit));
    sl
      ..registerSingleton(WatchInspectionQueue(inspections))
      ..registerSingleton(WatchPeople(management))
      ..registerFactory(
        () => ListingsBloc(watchLiveListings: WatchLiveListings(listings)),
      )
      ..registerFactory(
        () => ManagerActionsCubit(
          setSuspended: SetSuspended(management),
          assign: AssignInspection(management),
          takeDown: TakeDownListing(management),
        ),
      )
      ..registerFactory(
        () => CreateInspectorCubit(
          createInspector: CreateInspector(management, PasswordGenerator()),
        ),
      )
      ..registerFactory(
        () =>
            ChangePasswordCubit(changePassword: ChangePassword(authRepository)),
      );
  });
  tearDown(sl.reset);

  Future<MockAuthCubit> pump(
    WidgetTester tester,
    AppUser user, {
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final cubit = mockAuthCubit(Authenticated(user));
    await tester.pumpWidget(
      BidCarApp(
        authCubit: cubit,
        favouritesCubit: mockFavouritesCubit(),
        router: buildRouter(cubit),
      ),
    );
    await tester.pumpAndSettle();
    return cubit;
  }

  Future<void> tab(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('manager-nav')),
        matching: find.text(label),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  testWidgets('managers get their own tabs, not the members\' bar', (t) async {
    await pump(t, TestUsers.manager);
    expect(find.byKey(const Key('manager-nav')), findsOneWidget);
    expect(find.byKey(const Key('bottom-nav')), findsNothing);
    expect(find.text('Omar Inspector is inspecting'), findsOneWidget);
  });

  testWidgets('every tab fits with large text', (t) async {
    await pump(t, TestUsers.manager, textScale: 1.3);
    for (final label in ['Inspectors', 'Members', 'Listings']) {
      await tab(t, label);
      expect(t.takeException(), isNull, reason: label);
    }
  });

  testWidgets('assigns a waiting car', (t) async {
    await pump(t, TestUsers.manager);
    await tapKey(t, 'assign-waiting');
    await tapKey(t, 'pick-inspector-1');
    verify(
      () => management.assign(
        requestId: 'waiting',
        inspector: TestUsers.inspector,
      ),
    ).called(1);
    expect(find.text('Assigned to Omar Inspector.'), findsOneWidget);
  });

  testWidgets('moving a started inspection asks first', (t) async {
    await pump(t, TestUsers.manager);
    await tapKey(t, 'assign-started');
    // The one who has it isn't offered again.
    expect(find.byKey(const Key('pick-inspector-1')), findsNothing);
    await tapKey(t, 'pick-queue');
    expect(find.text('Move this inspection?'), findsOneWidget);
    verifyNever(() => management.assign(requestId: any(named: 'requestId')));
    await tapKey(t, 'confirm-action');
    verify(() => management.assign(requestId: 'started')).called(1);
  });

  testWidgets('adds an inspector, shows the login once and copies it', (
    t,
  ) async {
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await pump(t, TestUsers.manager);
    await tab(t, 'Inspectors');
    await tapKey(t, 'add-inspector');
    await tapKey(t, 'inspector-create');
    expect(find.text('Enter your email'), findsOneWidget);

    await t.enterText(find.byKey(const Key('inspector-name')), 'Bilal');
    await t.enterText(
      find.byKey(const Key('inspector-email')),
      'bilal@bidcar.pk',
    );
    await tapKey(t, 'inspector-create');

    final password = t
        .widget<SelectableText>(find.byKey(const Key('new-password')))
        .data!;
    verify(
      () => management.createInspector(
        managerId: TestUsers.manager.uid,
        name: 'Bilal',
        email: 'bilal@bidcar.pk',
        password: password,
      ),
    ).called(1);
    await tapKey(t, 'copy-login');
    expect(copied, contains(password));
    expect(find.text('Copied'), findsOneWidget);

    // Back can't lose it; Done closes it.
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('new-password')), findsOneWidget);
    await tapKey(t, 'login-done');
    expect(find.byKey(const Key('new-password')), findsNothing);
  });

  testWidgets('suspends a member with a reason, and restores one', (t) async {
    await pump(t, TestUsers.manager);
    await tab(t, 'Members');
    await tapKey(t, 'toggle-member-1');
    await tapKey(t, 'confirm-reason');
    expect(find.text('Give a reason; they will see it'), findsOneWidget);
    await t.enterText(find.byKey(const Key('reason-field')), 'Fake offers');
    await tapKey(t, 'confirm-reason');
    verify(
      () => management.setSuspended(
        uid: 'member-1',
        suspended: true,
        reason: 'Fake offers',
      ),
    ).called(1);

    await tapKey(t, 'toggle-member-3');
    verify(() => management.setSuspended(uid: 'member-3', suspended: false))
        .called(1);
  });

  testWidgets('finds a member by email', (t) async {
    await pump(t, TestUsers.manager);
    await tab(t, 'Members');
    await t.enterText(find.byKey(const Key('people-search')), 'zain@');
    await t.pumpAndSettle();
    expect(find.text('Zain Raza'), findsOneWidget);
    expect(find.text('Ali Khan'), findsNothing);
  });

  testWidgets('takes a car down with a reason', (t) async {
    await pump(t, TestUsers.manager);
    await tab(t, 'Listings');
    await tapKey(t, 'take-down-l1');
    await t.enterText(find.byKey(const Key('reason-field')), 'Wrong papers');
    await tapKey(t, 'confirm-reason');
    verify(() => management.takeDown(listingId: 'l1', reason: 'Wrong papers'))
        .called(1);
  });

  testWidgets('a suspended member sees why, and can log out', (t) async {
    final cubit = await pump(t, TestUsers.suspended);
    expect(find.text('Your account is suspended'), findsOneWidget);
    expect(find.text('Reason: Fake offers'), findsOneWidget);
    await tapKey(t, 'suspended-logout');
    verify(cubit.signOut).called(1);
  });

  testWidgets('a new inspector sets their own password', (t) async {
    when(
      () => authRepository.changePassword(
        current: any(named: 'current'),
        next: any(named: 'next'),
      ),
    ).thenAnswer((_) async => const Right(unit));
    await pump(t, TestUsers.newInspector);
    expect(find.text('Choose your password'), findsOneWidget);

    Future<void> fill(String key, String text) =>
        t.enterText(find.byKey(Key(key)), text);
    await fill('password-current', 'Temp2345pass');
    await fill('password-next', 'my-own-secret');
    await fill('password-again', 'my-own-typo');
    await t.ensureVisible(find.byKey(const Key('password-submit')));
    await tapKey(t, 'password-submit');
    expect(find.text("The two passwords don't match"), findsOneWidget);

    await fill('password-again', 'my-own-secret');
    await t.ensureVisible(find.byKey(const Key('password-submit')));
    await tapKey(t, 'password-submit');
    verify(
      () => authRepository.changePassword(
        current: 'Temp2345pass',
        next: 'my-own-secret',
      ),
    ).called(1);
  });
}
