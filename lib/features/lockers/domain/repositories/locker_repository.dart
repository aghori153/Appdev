import '../entities/locker.dart';

abstract class LockerRepository {
  Stream<List<Locker>> watchLockers();

  Future<void> addLockers(int count);

  Future<void> bookLocker({required String lockerId, required String userId});
  Future<void> releaseLocker({required String lockerId, required String userId});
}
