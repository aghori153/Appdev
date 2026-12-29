import '../entities/locker.dart';
import '../failures/locker_failure.dart';
import '../repositories/locker_repository.dart';

class ReleaseLocker {
  const ReleaseLocker(this._repository);

  final LockerRepository _repository;

  Future<void> call({required Locker locker, required String userId}) async {
    if (!locker.isHeldBy(userId)) throw const NotYours();
    await _repository.releaseLocker(lockerId: locker.id, userId: userId);
  }
}
