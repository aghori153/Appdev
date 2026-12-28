import 'package:equatable/equatable.dart';

/// Where a request is in its life: a member asks, an inspector takes it,
/// photographs the car and publishes the listing.
enum InspectionStatus {
  pending('Waiting for an inspector'),
  inProgress('Being inspected'),
  published('Live');

  const InspectionStatus(this.label);

  final String label;

  static InspectionStatus fromName(String? value) => InspectionStatus.values
      .firstWhere((s) => s.name == value, orElse: () => pending);
}

/// The car details a member fills in when asking for an inspection.
class CarDetails extends Equatable {
  const CarDetails({
    required this.make,
    required this.model,
    required this.year,
    required this.mileageKm,
    required this.city,
    required this.askingPrice,
    required this.transmission,
    required this.fuel,
    required this.address,
    required this.phone,
    this.notes = '',
  });

  final String make;
  final String model;
  final int year;
  final int mileageKm;
  final String city;

  /// In rupees.
  final int askingPrice;
  final String transmission;
  final String fuel;

  /// Where the inspector should come to see the car.
  final String address;
  final String phone;

  /// Anything the inspector should know ("AC not cold", "new tyres").
  final String notes;

  String get title => '$year $make $model';

  @override
  List<Object?> get props => [
    make,
    model,
    year,
    mileageKm,
    city,
    askingPrice,
    transmission,
    fuel,
    address,
    phone,
    notes,
  ];
}

/// A member's request to have their car inspected and listed.
/// Stored at `inspectionRequests/{id}`; the published listing reuses the id.
class InspectionRequest extends Equatable {
  const InspectionRequest({
    required this.id,
    required this.sellerId,
    required this.sellerName,
    required this.car,
    required this.createdAt,
    this.status = InspectionStatus.pending,
    this.inspectorId,
    this.inspectorName,
  });

  final String id;
  final String sellerId;
  final String sellerName;
  final CarDetails car;
  final InspectionStatus status;
  final String? inspectorId;
  final String? inspectorName;
  final DateTime createdAt;

  /// The listing that this request becomes once published.
  String get listingId => id;

  @override
  List<Object?> get props => [
    id,
    sellerId,
    sellerName,
    car,
    status,
    inspectorId,
    inspectorName,
    createdAt,
  ];
}
