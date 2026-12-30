import 'package:equatable/equatable.dart';

import 'damage_hotspot.dart';

enum ListingStatus {
  live,
  sold,

  /// Taken off BidCar, e.g. replaced by a re-inspection.
  withdrawn;

  static ListingStatus fromName(String? value) => ListingStatus.values
      .firstWhere((s) => s.name == value, orElse: () => live);
}

/// Where a still photo belongs in the Photos tab.
enum PhotoSection { exterior, interior }

/// A still photo shown in the Photos tab, with a caption.
class ListingPhoto extends Equatable {
  const ListingPhoto({
    required this.url,
    required this.label,
    required this.section,
  });

  final String url;
  final String label;
  final PhotoSection section;

  @override
  List<Object?> get props => [url, label, section];
}

/// An inspected car for sale.
class Listing extends Equatable {
  const Listing({
    required this.id,
    required this.sellerId,
    required this.make,
    required this.model,
    required this.year,
    required this.mileageKm,
    required this.city,
    required this.askingPrice,
    required this.transmission,
    required this.fuel,
    required this.exteriorFrames,
    required this.publishedAt,
    this.interiorFrames = const [],
    this.interiorPhotos = const [],
    this.hotspots = const [],
    this.status = ListingStatus.live,
    this.highestBid,
    this.offerCount = 0,
    this.topBidderId,
    this.acceptedOfferId,
    this.windowNumber = 1,
    this._windowEndsAt,
    this.previousAskingPrice,
    this.reservedFor,
    this.reservedUntil,
    this.takenDownReason,
  });

  final String id;
  final String sellerId;
  final String make;
  final String model;
  final int year;
  final int mileageKm;
  final String city;

  /// In rupees.
  final int askingPrice;
  final String transmission;
  final String fuel;

  /// The exterior 360° spin: photos walking round the car, frame 0 being the
  /// front three-quarter view.
  final List<String> exteriorFrames;

  /// The interior 360° spin: photos turning round from the driver's seat.
  /// Empty when the inspector didn't capture one.
  final List<String> interiorFrames;

  /// Labelled interior shots (dashboard, odometer, seats, boot...).
  final List<ListingPhoto> interiorPhotos;

  final List<DamageHotspot> hotspots;
  final ListingStatus status;

  /// Current top offer in rupees, or null before the first offer.
  final int? highestBid;
  final int offerCount;

  /// Who made the current top offer, so a buyer can be told they've been
  /// outbid without reading every offer.
  final String? topBidderId;

  /// The offer the seller accepted, once the car is sold.
  final String? acceptedOfferId;

  /// Which bidding window this is: 1 for the first, up to 4 after three
  /// free renewals.
  final int windowNumber;

  final DateTime? _windowEndsAt;

  /// When the current bidding window closes. Listings saved before bidding
  /// windows existed get a week from publishing.
  DateTime get windowEndsAt =>
      _windowEndsAt ?? publishedAt.add(const Duration(days: 7));

  /// The asking price before the seller last lowered it, for the
  /// "Price lowered" badge. Null if it was never lowered.
  final int? previousAskingPrice;

  /// Set when the seller accepted an offer from a buyer whose group has a
  /// car they want more: the car is held for [reservedFor] until
  /// [reservedUntil] while they choose. No answer by then means they take it.
  final String? reservedFor;
  final DateTime? reservedUntil;

  /// Why a manager took this car off BidCar. Null for a car that was
  /// withdrawn for a re-inspection, or never withdrawn.
  final String? takenDownReason;

  bool get priceLowered =>
      previousAskingPrice != null && previousAskingPrice! > askingPrice;
  final DateTime publishedAt;

  String get title => '$year $make $model';

  /// The photo shown on cards.
  String get coverImage => exteriorFrames.first;

  bool get hasInteriorSpin => interiorFrames.isNotEmpty;

  bool get isLive => status == ListingStatus.live;

  /// The price buyers compete against: the top offer if there is one.
  int get currentPrice => highestBid ?? askingPrice;

  /// Eight evenly spaced angles from the exterior spin, for the Photos tab,
  /// so the inspector doesn't have to shoot the same views twice.
  List<ListingPhoto> get keyExteriorPhotos {
    final count = exteriorFrames.length;
    if (count == 0) return const [];
    final shots = <ListingPhoto>[];
    final seen = <int>{};
    for (var i = 0; i < keyAngleLabels.length; i++) {
      final index = (i * count / keyAngleLabels.length).round() % count;
      if (!seen.add(index)) continue;
      shots.add(
        ListingPhoto(
          url: exteriorFrames[index],
          label: keyAngleLabels[i],
          section: PhotoSection.exterior,
        ),
      );
    }
    return shots;
  }

  /// Names of the eight key angles. The inspector starts at the front-left
  /// corner and walks round with the car on their right, so the angles come
  /// in this order.
  static const keyAngleLabels = [
    'Front three-quarter',
    'Front',
    'Front right',
    'Right side',
    'Rear right',
    'Rear',
    'Rear left',
    'Left side',
  ];

  /// Close-up photos of damage in one [section], captioned with the damage.
  List<ListingPhoto> damageCloseUps(PhotoSection section) {
    final view = section == PhotoSection.exterior
        ? SpinView.exterior
        : SpinView.interior;
    return [
      for (final h in hotspots)
        if (h.view == view && h.closeUpUrl != null)
          ListingPhoto(url: h.closeUpUrl!, label: h.title, section: section),
    ];
  }

  @override
  List<Object?> get props => [
    id,
    sellerId,
    make,
    model,
    year,
    mileageKm,
    city,
    askingPrice,
    transmission,
    fuel,
    exteriorFrames,
    interiorFrames,
    interiorPhotos,
    hotspots,
    status,
    highestBid,
    offerCount,
    topBidderId,
    acceptedOfferId,
    windowNumber,
    windowEndsAt,
    previousAskingPrice,
    reservedFor,
    reservedUntil,
    takenDownReason,
    publishedAt,
  ];
}
