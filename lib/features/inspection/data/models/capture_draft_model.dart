import '../../../listings/domain/entities/damage_hotspot.dart';
import '../../domain/entities/inspection_capture.dart';

/// Converts a capture to and from the draft's JSON manifest.
///
/// Photos are saved as file names only, not full paths: on iPhone the app's
/// folder moves when the app is updated, so a stored full path would break.
/// [folder] is put back in front of each name when loading.
abstract final class CaptureDraftModel {
  static Map<String, dynamic> toJson(InspectionCapture c) => {
    'requestId': c.requestId,
    'exterior': [for (final p in c.exterior) _name(p)],
    'interior': [for (final p in c.interior) _name(p)],
    'shots': {for (final e in c.shots.entries) e.key.name: _name(e.value)},
    'damage': [
      for (final d in c.damage)
        {
          'id': d.id,
          'view': d.view.name,
          'frame': d.frame,
          'x': d.x,
          'y': d.y,
          'title': d.title,
          'note': d.note,
          'severity': d.severity.name,
          'closeUp': d.closeUpPath == null ? null : _name(d.closeUpPath!),
        },
    ],
    'uploaded': c.uploaded,
  };

  static InspectionCapture fromJson(Map<String, dynamic> json, String folder) {
    String path(Object? name) => '$folder/$name';
    List<String> paths(Object? list) =>
        list is List ? [for (final n in list) path(n)] : const [];
    final shots = json['shots'] is Map ? json['shots'] as Map : const {};
    final damage = json['damage'] is List ? json['damage'] as List : const [];
    final uploaded = json['uploaded'] is Map
        ? json['uploaded'] as Map
        : const {};
    return InspectionCapture(
      requestId: json['requestId'] as String? ?? '',
      exterior: paths(json['exterior']),
      interior: paths(json['interior']),
      shots: {
        for (final e in shots.entries)
          ?InteriorShot.fromName(e.key as String?): path(e.value),
      },
      damage: [
        for (final d in damage)
          if (d is Map)
            DamageNote(
              id: d['id'] as String? ?? '',
              view: SpinView.fromName(d['view'] as String?),
              frame: (d['frame'] as num?)?.toInt() ?? 0,
              x: ((d['x'] as num?)?.toDouble() ?? 0.5).clamp(0.0, 1.0),
              y: ((d['y'] as num?)?.toDouble() ?? 0.5).clamp(0.0, 1.0),
              title: d['title'] as String? ?? '',
              note: d['note'] as String? ?? '',
              severity: DamageSeverity.fromName(d['severity'] as String?),
              closeUpPath: d['closeUp'] == null ? null : path(d['closeUp']),
            ),
      ],
      uploaded: {
        for (final e in uploaded.entries) e.key.toString(): e.value.toString(),
      },
    );
  }

  static String _name(String path) => path.split(RegExp(r'[/\\]')).last;
}
