import '../entities/locker.dart';
import '../failures/locker_failure.dart';
import '../repositories/locker_repository.dart';

class BookLocker {
  const BookLocker(this._repository);

  final LockerRepository _repository;

  Future<void> call({
    required Locker locker,
    required List<Locker> allLockers,
    required String userId,
  }) async {
    if (!locker.isAvailable) throw const LockerTaken();
    if (allLockers.any((other) => other.isHeldBy(userId))) {
      throw const AlreadyHolding();
    }
    await _repository.bookLocker(lockerId: locker.id, userId: userId);
  }
}
