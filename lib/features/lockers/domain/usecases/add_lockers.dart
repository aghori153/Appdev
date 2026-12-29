
import '../repositories/locker_repository.dart';

class AddLockers {
  const AddLockers(this._repository);

  static const lockerCount = 12;

  final LockerRepository _repository;

  Future<void> call() => _repository.addLockers(lockerCount);
}
