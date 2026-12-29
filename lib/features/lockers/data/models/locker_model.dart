import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/locker.dart';

class LockerModel extends Locker {
  const LockerModel({
    required super.id,
    required super.number,
    required super.status,
    super.bookedBy,
  });

  factory LockerModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};

    return LockerModel(
      id: doc.id,
      number: data['lockerNumber'] as int? ?? 0,
      status: data['status'] == LockerStatus.available.name
          ? LockerStatus.available
          : LockerStatus.booked,
      bookedBy: data['bookedBy'] as String?,
    );
  }

  static Map<String, dynamic> newLockerData(int number) => {
        'lockerNumber': number,
        ...availableData,
      };

  static Map<String, dynamic> bookedData(String userId) => {
        'status': LockerStatus.booked.name,
        'bookedBy': userId,
      };

  static Map<String, dynamic> get availableData => {
        'status': LockerStatus.available.name,
        'bookedBy': null,
      };
}
