import 'package:locker_booking/features/lockers/domain/entities/locker.dart';
import 'package:locker_booking/features/lockers/domain/repositories/locker_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockLockerRepository extends Mock implements LockerRepository {}

const availableLocker =
    Locker(id: '1', number: 1, status: LockerStatus.available);

const myLocker =
    Locker(id: '2', number: 2, status: LockerStatus.booked, bookedBy: 'bob');

const takenLocker =
    Locker(id: '3', number: 3, status: LockerStatus.booked, bookedBy: 'alice');
