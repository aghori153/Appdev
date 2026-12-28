import 'package:equatable/equatable.dart';

import '../../../listings/domain/entities/damage_hotspot.dart';

/// How many photos each spin needs.
abstract final class CaptureSpec {
  /// One photo every 10° walking round the car.
  static const exteriorFrames = 36;

  /// One photo every 30° turning round from the driver's seat.
  static const interiorFrames = 12;
}

/// The labelled interior shots, in the order the inspector takes them.
enum InteriorShot {
  dashboard('Dashboard'),
  odometer('Odometer'),
  infotainment('Infotainment'),
  frontSeats('Front seats'),
  rearSeats('Rear seats'),
  roofLining('Roof lining'),
  boot('Boot'),
  engineBay('Engine bay');

  const InteriorShot(this.label);

  final String label;

  static InteriorShot? fromName(String? value) {
    for (final s in values) {
      if (s.name == value) return s;
    }
    return null;
  }
}

/// A damage point the inspector marked, before it's uploaded. Same as
/// [DamageHotspot] but the close-up is still a file on the phone.
class DamageNote extends Equatable {
  const DamageNote({
    required this.id,
    required this.view,
    required this.frame,
    required this.x,
    required this.y,
    required this.title,
    required this.note,
    required this.severity,
    this.closeUpPath,
  });

  final String id;
  final SpinView view;
  final int frame;
  final double x;
  final double y;
  final String title;
  final String note;
  final DamageSeverity severity;
  final String? closeUpPath;

  @override
  List<Object?> get props => [
    id,
    view,
    frame,
    x,
    y,
    title,
    note,
    severity,
    closeUpPath,
  ];
}

/// One photo waiting to be uploaded: [key] is its name in storage, [path]
/// the file on the phone.
class PendingPhoto extends Equatable {
  PendingPhoto(this.path) : key = InspectionCapture.keyOf(path);

  final String key;
  final String path;

  @override
  List<Object?> get props => [key, path];
}

/// Everything the inspector has photographed for one request so far.
/// Photos are file paths on the phone until they are uploaded; [uploaded]
/// remembers which have already gone up, so a retry skips them.
class InspectionCapture extends Equatable {
  const InspectionCapture({
    required this.requestId,
    this.exterior = const [],
    this.interior = const [],
    this.shots = const {},
    this.damage = const [],
    this.uploaded = const {},
  });

  final String requestId;
  final List<String> exterior;
  final List<String> interior;
  final Map<InteriorShot, String> shots;
  final List<DamageNote> damage;

  /// Storage key ([keyOf]) to public URL, for photos already uploaded.
  final Map<String, String> uploaded;

  bool get exteriorComplete => exterior.length >= CaptureSpec.exteriorFrames;
  bool get interiorComplete => interior.length >= CaptureSpec.interiorFrames;
  bool get isEmpty =>
      exterior.isEmpty && interior.isEmpty && shots.isEmpty && damage.isEmpty;

  /// A listing needs the full exterior spin. The interior spin is all or
  /// nothing: a half spin would jump when turned.
  bool get readyToPublish =>
      exteriorComplete && (interior.isEmpty || interiorComplete);

  /// Every photo, in upload order: spins first so a slow connection fails
  /// early rather than on the last close-up.
  List<PendingPhoto> get photos => [
    for (final path in exterior) PendingPhoto(path),
    for (final path in interior) PendingPhoto(path),
    for (final shot in InteriorShot.values)
      if (shots[shot] != null) PendingPhoto(shots[shot]!),
    for (final d in damage)
      if (d.closeUpPath != null) PendingPhoto(d.closeUpPath!),
  ];

  /// A photo's storage name: its file name without the extension. The draft
  /// store gives every photo a unique file name, so a retaken photo gets a
  /// new name and never reuses an old upload.
  static String keyOf(String path) {
    final name = path.split(RegExp(r'[/\\]')).last;
    final dot = name.lastIndexOf('.');
    return dot > 0 ? name.substring(0, dot) : name;
  }

  /// The public URL of an uploaded photo, or null if it isn't up yet.
  String? urlOf(String path) => uploaded[keyOf(path)];

  InspectionCapture copyWith({
    List<String>? exterior,
    List<String>? interior,
    Map<InteriorShot, String>? shots,
    List<DamageNote>? damage,
    Map<String, String>? uploaded,
  }) {
    return InspectionCapture(
      requestId: requestId,
      exterior: exterior ?? this.exterior,
      interior: interior ?? this.interior,
      shots: shots ?? this.shots,
      damage: damage ?? this.damage,
      uploaded: uploaded ?? this.uploaded,
    );
  }

  @override
  List<Object?> get props => [
    requestId,
    exterior,
    interior,
    shots,
    damage,
    uploaded,
  ];
}
