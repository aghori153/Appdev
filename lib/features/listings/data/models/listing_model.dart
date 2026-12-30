import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/damage_hotspot.dart';
import '../../domain/entities/listing.dart';

/// Converts listings to and from `listings/{id}` documents.
///
/// Document shape:
/// ```
/// make, model, year, mileageKm, city, askingPrice, transmission, fuel,
/// sellerId, status ('live' | 'sold'), highestBid, offerCount, topBidderId,
/// acceptedOfferId, publishedAt, windowNumber, windowEndsAt,
/// previousAskingPrice, reservedFor, reservedUntil,
/// exteriorFrames: [url], interiorFrames: [url],
/// interiorPhotos: [{url, label}],
/// hotspots: [{id, view, frame, x, y, title, note, severity, closeUpUrl}]
/// ```
abstract final class ListingModel {
  static Listing fromMap(String id, Map<String, dynamic> map) {
    return Listing(
      id: id,
      sellerId: map['sellerId'] as String? ?? '',
      make: map['make'] as String? ?? '',
      model: map['model'] as String? ?? '',
      year: (map['year'] as num?)?.toInt() ?? 0,
      mileageKm: (map['mileageKm'] as num?)?.toInt() ?? 0,
      city: map['city'] as String? ?? '',
      askingPrice: (map['askingPrice'] as num?)?.toInt() ?? 0,
      transmission: map['transmission'] as String? ?? '',
      fuel: map['fuel'] as String? ?? '',
      status: ListingStatus.fromName(map['status'] as String?),
      highestBid: (map['highestBid'] as num?)?.toInt(),
      offerCount: (map['offerCount'] as num?)?.toInt() ?? 0,
      topBidderId: map['topBidderId'] as String?,
      acceptedOfferId: map['acceptedOfferId'] as String?,
      windowNumber: (map['windowNumber'] as num?)?.toInt() ?? 1,
      // Listings from before bidding windows existed get a week from
      // publishing (the Listing default).
      windowEndsAt: map['windowEndsAt'] == null
          ? null
          : _date(map['windowEndsAt']),
      previousAskingPrice: (map['previousAskingPrice'] as num?)?.toInt(),
      reservedFor: map['reservedFor'] as String?,
      reservedUntil: map['reservedUntil'] == null
          ? null
          : _date(map['reservedUntil']),
      takenDownReason: map['takenDownReason'] as String?,
      publishedAt: _date(map['publishedAt']),
      exteriorFrames: _strings(map['exteriorFrames']),
      interiorFrames: _strings(map['interiorFrames']),
      interiorPhotos: [
        for (final p in _maps(map['interiorPhotos']))
          ListingPhoto(
            url: p['url'] as String? ?? '',
            label: p['label'] as String? ?? '',
            section: PhotoSection.interior,
          ),
      ],
      hotspots: [for (final h in _maps(map['hotspots'])) _hotspot(h)],
    );
  }

  static Map<String, dynamic> toMap(Listing l) => {
    'sellerId': l.sellerId,
    'make': l.make,
    'model': l.model,
    'year': l.year,
    'mileageKm': l.mileageKm,
    'city': l.city,
    'askingPrice': l.askingPrice,
    'transmission': l.transmission,
    'fuel': l.fuel,
    'status': l.status.name,
    'highestBid': l.highestBid,
    'offerCount': l.offerCount,
    'topBidderId': l.topBidderId,
    'acceptedOfferId': l.acceptedOfferId,
    'windowNumber': l.windowNumber,
    'windowEndsAt': Timestamp.fromDate(l.windowEndsAt),
    'previousAskingPrice': l.previousAskingPrice,
    'reservedFor': l.reservedFor,
    'reservedUntil': l.reservedUntil == null
        ? null
        : Timestamp.fromDate(l.reservedUntil!),
    'publishedAt': Timestamp.fromDate(l.publishedAt),
    'exteriorFrames': l.exteriorFrames,
    'interiorFrames': l.interiorFrames,
    'interiorPhotos': [
      for (final p in l.interiorPhotos) {'url': p.url, 'label': p.label},
    ],
    'hotspots': [
      for (final h in l.hotspots)
        {
          'id': h.id,
          'view': h.view.name,
          'frame': h.frame,
          'x': h.x,
          'y': h.y,
          'title': h.title,
          'note': h.note,
          'severity': h.severity.name,
          'closeUpUrl': h.closeUpUrl,
        },
    ],
  };

  static DamageHotspot _hotspot(Map<String, dynamic> h) {
    return DamageHotspot(
      id: h['id'] as String? ?? '',
      view: SpinView.fromName(h['view'] as String?),
      frame: (h['frame'] as num?)?.toInt() ?? 0,
      x: ((h['x'] as num?)?.toDouble() ?? 0.5).clamp(0.0, 1.0),
      y: ((h['y'] as num?)?.toDouble() ?? 0.5).clamp(0.0, 1.0),
      title: h['title'] as String? ?? '',
      note: h['note'] as String? ?? '',
      severity: DamageSeverity.fromName(h['severity'] as String?),
      closeUpUrl: h['closeUpUrl'] as String?,
    );
  }

  static DateTime _date(Object? value) => switch (value) {
    final Timestamp t => t.toDate(),
    final DateTime d => d,
    _ => DateTime.fromMillisecondsSinceEpoch(0),
  };

  static List<String> _strings(Object? value) =>
      value is List ? [for (final v in value) v.toString()] : const [];

  static List<Map<String, dynamic>> _maps(Object? value) => value is List
      ? [
          for (final v in value)
            if (v is Map) Map<String, dynamic>.from(v),
        ]
      : const [];
}
