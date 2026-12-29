import '../entities/locker.dart';
import '../repositories/locker_repository.dart';

class WatchLockers {
  const WatchLockers(this._repository);

  final LockerRepository _repository;

  Stream<List<Locker>> call() => _repository.watchLockers();
}
