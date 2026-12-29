import 'package:locker_booking/features/lockers/domain/failures/locker_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:locker_booking/features/lockers/domain/usecases/release_locker.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/test_lockers.dart';

void main() {
  late MockLockerRepository repository;
  late ReleaseLocker releaseLocker;

  setUp(() {
    repository = MockLockerRepository();
    releaseLocker = ReleaseLocker(repository);
  });

  test('releases a locker you hold', () async {
    when(() => repository.releaseLocker(lockerId: '2', userId: 'bob'))
        .thenAnswer((_) async {});

    await releaseLocker(locker: myLocker, userId: 'bob');

    verify(() => repository.releaseLocker(lockerId: '2', userId: 'bob'))
        .called(1);
  });

  test('rejects a locker held by someone else', () async {
    await expectLater(
      releaseLocker(locker: takenLocker, userId: 'bob'),
      throwsA(isA<NotYours>()),
    );
    verifyZeroInteractions(repository);
  });

  test('rejects a locker nobody holds', () async {
    await expectLater(
      releaseLocker(locker: availableLocker, userId: 'bob'),
      throwsA(isA<NotYours>()),
    );
    verifyZeroInteractions(repository);
  });
}
