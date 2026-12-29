import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:locker_booking/features/lockers/domain/failures/locker_failure.dart';
import 'package:locker_booking/features/lockers/domain/usecases/add_lockers.dart';
import 'package:locker_booking/features/lockers/domain/usecases/book_locker.dart';
import 'package:locker_booking/features/lockers/domain/usecases/release_locker.dart';
import 'package:locker_booking/features/lockers/domain/usecases/watch_lockers.dart';
import 'package:locker_booking/features/lockers/presentation/cubit/lockers_cubit.dart';
import 'package:locker_booking/features/lockers/presentation/cubit/lockers_state.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/test_lockers.dart';

void main() {
  late MockLockerRepository repository;

  setUp(() => repository = MockLockerRepository());

  LockersCubit buildCubit() => LockersCubit(
        watchLockers: WatchLockers(repository),
        addLockers: AddLockers(repository),
        bookLocker: BookLocker(repository),
        releaseLocker: ReleaseLocker(repository),
      );

  blocTest<LockersCubit, LockersState>(
    'emits loading then loaded',
    setUp: () => when(() => repository.watchLockers())
        .thenAnswer((_) => Stream.value([availableLocker])),
    build: buildCubit,
    act: (cubit) => cubit.start(),
    expect: () => const [
      LockersLoading(),
      LockersLoaded([availableLocker]),
    ],
  );

  blocTest<LockersCubit, LockersState>(
    'emits loading then empty',
    setUp: () => when(() => repository.watchLockers())
        .thenAnswer((_) => Stream.value([])),
    build: buildCubit,
    act: (cubit) => cubit.start(),
    expect: () => const [LockersLoading(), LockersEmpty()],
  );

  blocTest<LockersCubit, LockersState>(
    'emits loading then error',
    setUp: () => when(() => repository.watchLockers())
        .thenAnswer((_) => Stream.error(const LockerFailure('Offline'))),
    build: buildCubit,
    act: (cubit) => cubit.start(),
    expect: () => const [LockersLoading(), LockersError('Offline')],
  );
}
