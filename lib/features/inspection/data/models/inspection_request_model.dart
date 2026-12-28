import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/inspection_request.dart';

/// Converts requests to and from `inspectionRequests/{id}` documents.
///
/// Document shape:
/// ```
/// sellerId, sellerName, status ('pending' | 'inProgress' | 'published'),
/// inspectorId, inspectorName, createdAt,
/// car: {make, model, year, mileageKm, city, askingPrice, transmission,
///       fuel, address, phone, notes}
/// ```
abstract final class InspectionRequestModel {
  static InspectionRequest fromMap(String id, Map<String, dynamic> map) {
    final car = map['car'] is Map
        ? Map<String, dynamic>.from(map['car'] as Map)
        : const <String, dynamic>{};
    return InspectionRequest(
      id: id,
      sellerId: map['sellerId'] as String? ?? '',
      sellerName: map['sellerName'] as String? ?? '',
      status: InspectionStatus.fromName(map['status'] as String?),
      inspectorId: map['inspectorId'] as String?,
      inspectorName: map['inspectorName'] as String?,
      createdAt: _date(map['createdAt']),
      car: CarDetails(
        make: car['make'] as String? ?? '',
        model: car['model'] as String? ?? '',
        year: (car['year'] as num?)?.toInt() ?? 0,
        mileageKm: (car['mileageKm'] as num?)?.toInt() ?? 0,
        city: car['city'] as String? ?? '',
        askingPrice: (car['askingPrice'] as num?)?.toInt() ?? 0,
        transmission: car['transmission'] as String? ?? '',
        fuel: car['fuel'] as String? ?? '',
        address: car['address'] as String? ?? '',
        phone: car['phone'] as String? ?? '',
        notes: car['notes'] as String? ?? '',
      ),
    );
  }

  static Map<String, dynamic> carToMap(CarDetails c) => {
    'make': c.make,
    'model': c.model,
    'year': c.year,
    'mileageKm': c.mileageKm,
    'city': c.city,
    'askingPrice': c.askingPrice,
    'transmission': c.transmission,
    'fuel': c.fuel,
    'address': c.address,
    'phone': c.phone,
    'notes': c.notes,
  };

  /// A brand-new request. The server fills in `createdAt`, so every phone
  /// agrees on the order even if its clock is wrong.
  static Map<String, dynamic> newRequest({
    required String sellerId,
    required String sellerName,
    required CarDetails car,
  }) => {
    'sellerId': sellerId,
    'sellerName': sellerName,
    'status': InspectionStatus.pending.name,
    'inspectorId': null,
    'inspectorName': null,
    'createdAt': FieldValue.serverTimestamp(),
    'car': carToMap(car),
  };

  /// A server timestamp reads as null until the server has set it (the
  /// first, local snapshot), so treat that as "just now".
  static DateTime _date(Object? value) => switch (value) {
    final Timestamp t => t.toDate(),
    final DateTime d => d,
    _ => DateTime.now(),
  };
}
