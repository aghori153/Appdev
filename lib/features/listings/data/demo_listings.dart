import '../domain/entities/damage_hotspot.dart';
import '../domain/entities/listing.dart';

/// Six demo listings built from the bundled photos (rendered by
/// `tool/render_demo_spin.py` and `tool/render_demo_interior.py`), so search,
/// detail and offers can be shown before real inspections exist. An
/// inspector account writes them to Firestore from the account menu (debug
/// builds only); fixed ids make seeding twice harmless.
abstract final class DemoListings {
  static const _ext = 'assets/demo/exterior';
  static const _int = 'assets/demo/interior';

  static List<String> _exterior(String colour) => [
    for (var i = 0; i < 36; i++)
      '$_ext/$colour/frame_${i.toString().padLeft(2, '0')}.jpg',
  ];

  static final _interiorSpin = [
    for (var i = 0; i < 12; i++)
      '$_int/frame_${i.toString().padLeft(2, '0')}.jpg',
  ];

  static List<ListingPhoto> _interiorPhotos(String colour, int km) => [
    for (final (file, label) in [
      ('dashboard', 'Dashboard'),
      ('odometer_$km', 'Odometer'),
      ('infotainment', 'Infotainment'),
      ('front_seats', 'Front seats'),
      ('rear_seats', 'Rear seats'),
      ('roof_lining', 'Roof lining'),
      ('boot_$colour', 'Boot'),
      ('engine_bay', 'Engine bay'),
    ])
      ListingPhoto(
        url: '$_int/$file.jpg',
        label: label,
        section: PhotoSection.interior,
      ),
  ];

  /// Damage points with positions measured by the renderer.
  static DamageHotspot _rearBumper(String colour) => DamageHotspot(
    id: 'rear-bumper',
    frame: 22,
    x: 0.4891,
    y: 0.8029,
    title: 'Scratches on rear bumper',
    note:
        'Surface scratches about 12 cm long on the right of the rear '
        'bumper. Clear coat only; polishes out.',
    severity: DamageSeverity.minor,
    closeUpUrl: '$_ext/$colour/closeup_rear-bumper.jpg',
  );

  static DamageHotspot _frontDoor(String colour) => DamageHotspot(
    id: 'front-door',
    frame: 33,
    x: 0.4386,
    y: 0.6274,
    title: 'Dent in front-left door',
    note:
        'Shallow dent about 4 cm across below the handle. Paint intact; '
        'suitable for paintless dent repair.',
    severity: DamageSeverity.moderate,
    closeUpUrl: '$_ext/$colour/closeup_front-door.jpg',
  );

  static DamageHotspot _headlight(String colour) => DamageHotspot(
    id: 'headlight',
    frame: 7,
    x: 0.5008,
    y: 0.7445,
    title: 'Cracked right headlight',
    note:
        'Crack across the right headlight lens with some moisture '
        'inside. Lens replacement recommended.',
    severity: DamageSeverity.major,
    closeUpUrl: '$_ext/$colour/closeup_headlight.jpg',
  );

  static DamageHotspot _rearDoor(String colour) => DamageHotspot(
    id: 'rear-door',
    frame: 15,
    x: 0.3891,
    y: 0.6497,
    title: 'Scratch on rear-right door',
    note:
        'Light key scratch about 20 cm long. Through the clear coat in '
        'one spot; touch-up recommended.',
    severity: DamageSeverity.minor,
    closeUpUrl: '$_ext/$colour/closeup_rear-door.jpg',
  );

  static const _doorScuff = DamageHotspot(
    id: 'door-scuff',
    view: SpinView.interior,
    frame: 3,
    x: 0.5417,
    y: 0.7833,
    title: 'Scuffs on driver door panel',
    note:
        'Shoe scuffs on the lower driver door trim. Cosmetic; cleans up '
        'with trim restorer.',
    severity: DamageSeverity.minor,
    closeUpUrl: '$_int/closeup_door-scuff.jpg',
  );

  static Listing _car({
    required String id,
    required String make,
    required String model,
    required int year,
    required int km,
    required String city,
    required int price,
    required String transmission,
    required String colour,
    required int daysAgo,
    int? highestBid,
    int offers = 0,
    List<DamageHotspot> hotspots = const [],
    Duration endsIn = const Duration(days: 4),
    int? previousPrice,
  }) {
    return Listing(
      id: id,
      sellerId: 'demo-seller',
      make: make,
      model: model,
      year: year,
      mileageKm: km,
      city: city,
      askingPrice: price,
      transmission: transmission,
      fuel: 'Petrol',
      highestBid: highestBid,
      offerCount: offers,
      topBidderId: highestBid == null ? null : demoBuyerId(0),
      // Windows are set from the moment the demo is loaded, so the demo
      // cars are always open for bidding.
      windowEndsAt: DateTime.now().add(endsIn),
      previousAskingPrice: previousPrice,
      publishedAt: DateTime(2026, 12, 15).subtract(Duration(days: daysAgo)),
      exteriorFrames: _exterior(colour),
      interiorFrames: _interiorSpin,
      interiorPhotos: _interiorPhotos(colour, km),
      hotspots: hotspots,
    );
  }

  static final all = [
    _car(
      id: 'demo-civic-2019',
      endsIn: const Duration(days: 6),
      make: 'Honda',
      model: 'Civic Oriel',
      year: 2019,
      km: 48200,
      city: 'Karachi',
      price: 5200000,
      highestBid: 5050000,
      offers: 3,
      transmission: 'Automatic',
      colour: 'red',
      daysAgo: 1,
      hotspots: [
        _rearBumper('red'),
        _frontDoor('red'),
        _headlight('red'),
        _doorScuff,
      ],
    ),
    _car(
      id: 'demo-corolla-2021',
      endsIn: const Duration(days: 5, hours: 4),
      previousPrice: 6300000,
      make: 'Toyota',
      model: 'Corolla Altis Grande',
      year: 2021,
      km: 31000,
      city: 'Lahore',
      price: 6100000,
      transmission: 'Automatic',
      colour: 'white',
      daysAgo: 2,
      hotspots: [_rearDoor('white')],
    ),
    _car(
      id: 'demo-cultus-2018',
      endsIn: const Duration(hours: 3),
      make: 'Suzuki',
      model: 'Cultus VXL',
      year: 2018,
      km: 62000,
      city: 'Islamabad',
      price: 2450000,
      highestBid: 2380000,
      offers: 2,
      transmission: 'Manual',
      colour: 'blue',
      daysAgo: 3,
      hotspots: [_headlight('blue'), _frontDoor('blue')],
    ),
    _car(
      id: 'demo-yaris-2020',
      endsIn: const Duration(days: 2),
      make: 'Toyota',
      model: 'Yaris ATIV X',
      year: 2020,
      km: 40500,
      city: 'Karachi',
      price: 3800000,
      transmission: 'Automatic',
      colour: 'silver',
      daysAgo: 4,
    ),
    _car(
      id: 'demo-city-2017',
      endsIn: const Duration(hours: 20),
      make: 'Honda',
      model: 'City Aspire',
      year: 2017,
      km: 88000,
      city: 'Rawalpindi',
      price: 2700000,
      highestBid: 2650000,
      offers: 1,
      transmission: 'Manual',
      colour: 'white',
      daysAgo: 6,
      hotspots: [_rearBumper('white'), _doorScuff],
    ),
    _car(
      id: 'demo-sportage-2022',
      endsIn: const Duration(days: 4),
      make: 'Kia',
      model: 'Sportage AWD',
      year: 2022,
      km: 22000,
      city: 'Lahore',
      price: 8900000,
      highestBid: 8700000,
      offers: 4,
      transmission: 'Automatic',
      colour: 'black',
      daysAgo: 8,
      hotspots: [_rearDoor('black')],
    ),
  ];

  /// Demo buyers who made the bundled offers. None of them is a real
  /// account, so a member testing the app can outbid them.
  static const _buyers = [
    'Hamza Siddiqui',
    'Ayesha Raza',
    'Usman Tariq',
    'Sana Malik',
  ];

  static String demoBuyerId(int i) => 'demo-buyer-$i';

  /// The offers behind a demo listing's top offer: the top one first, each
  /// earlier offer Rs 50,000 lower, a day apart.
  static List<({String buyerId, String buyerName, int amount, DateTime at})>
  offersFor(Listing listing) {
    final top = listing.highestBid;
    if (top == null) return const [];
    return [
      for (var i = 0; i < listing.offerCount; i++)
        (
          buyerId: demoBuyerId(i),
          buyerName: _buyers[i % _buyers.length],
          amount: top - i * 50000,
          at: DateTime(2026, 12, 20).subtract(Duration(days: i)),
        ),
    ];
  }
}
