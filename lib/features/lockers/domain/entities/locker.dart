import 'package:equatable/equatable.dart';

enum LockerStatus { available, booked }
class Locker extends Equatable {
  const Locker({
    required this.id,
    required this.number,
    required this.status,
    this.bookedBy,
  });

  final String id;
  final int number;
  final LockerStatus status;
  final String? bookedBy;

  bool get isAvailable => status == LockerStatus.available;

  bool isHeldBy(String userId) => bookedBy == userId;


  @override
  List<Object?> get props => [id, number, status, bookedBy];
}
