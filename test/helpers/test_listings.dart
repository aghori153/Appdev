import 'package:bidcar/features/listings/domain/entities/damage_hotspot.dart';
import 'package:bidcar/features/listings/domain/entities/listing.dart';

/// Builds a listing for tests; override only what the test is about.
Listing testListing({
  String id = 'l1',
  String make = 'Honda',
  String model = 'Civic',
  int year = 2019,
  int mileageKm = 48000,
  String city = 'Karachi',
  int askingPrice = 4500000,
  int? highestBid,
  int offerCount = 0,
  String transmission = 'Automatic',
  String fuel = 'Petrol',
  ListingStatus status = ListingStatus.live,
  DateTime? publishedAt,
  int frames = 36,
  int interiorFrames = 12,
  List<DamageHotspot> hotspots = const [],
  List<ListingPhoto> interiorPhotos = const [],
}) {
  return Listing(
    id: id,
    sellerId: 'seller-$id',
    make: make,
    model: model,
    year: year,
    mileageKm: mileageKm,
    city: city,
    askingPrice: askingPrice,
    highestBid: highestBid,
    offerCount: offerCount,
    transmission: transmission,
    fuel: fuel,
    status: status,
    publishedAt: publishedAt ?? DateTime(2026, 12, 1),
    exteriorFrames: [for (var i = 0; i < frames; i++) 'ext_$i.jpg'],
    interiorFrames: [for (var i = 0; i < interiorFrames; i++) 'int_$i.jpg'],
    hotspots: hotspots,
    interiorPhotos: interiorPhotos,
  );
}
