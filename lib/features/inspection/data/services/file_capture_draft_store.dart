import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../domain/entities/inspection_capture.dart';
import '../../domain/services/photo_services.dart';
import '../models/capture_draft_model.dart';

/// Keeps each capture in its own folder in the app's documents directory:
/// `drafts/<requestId>/` with the photos and a `draft.json` manifest.
/// Unlike the camera's temporary folder, Android and iOS never clear this
/// behind the app's back.
class FileCaptureDraftStore implements CaptureDraftStore {
  FileCaptureDraftStore({Future<Directory> Function()? root})
    : _root = root ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _root;
  int _counter = 0;

  Future<Directory> _folder(String requestId) async {
    final root = await _root();
    final dir = Directory('${root.path}/drafts/$requestId');
    await dir.create(recursive: true);
    return dir;
  }

  @override
  Future<String> keepPhoto(
    String requestId,
    String prefix,
    String sourcePath,
  ) async {
    final dir = await _folder(requestId);
    // Time plus a counter: unique even for two photos in the same
    // microsecond.
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final target = '${dir.path}/${prefix}_${stamp}_${_counter++}.jpg';
    final source = File(sourcePath);
    try {
      await source.rename(target); // Instant when on the same disk.
    } on FileSystemException {
      await source.copy(target); // Different disks: copy, then tidy up.
      await source.delete();
    }
    return target;
  }

  @override
  Future<InspectionCapture?> load(String requestId) async {
    final dir = await _folder(requestId);
    final file = File('${dir.path}/draft.json');
    if (!file.existsSync()) return null;
    try {
      final json =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final capture = CaptureDraftModel.fromJson(json, dir.path);
      return _withoutMissingFiles(capture);
    } on FormatException {
      return null; // A half-written manifest: start again rather than crash.
    }
  }

  /// Writes to a temporary file and renames it over the old manifest.
  /// A rename is all-or-nothing, so a crash mid-save never leaves a broken
  /// draft.
  @override
  Future<void> save(InspectionCapture capture) async {
    final dir = await _folder(capture.requestId);
    final tmp = File('${dir.path}/draft.json.tmp');
    await tmp.writeAsString(jsonEncode(CaptureDraftModel.toJson(capture)));
    await tmp.rename('${dir.path}/draft.json');
  }

  @override
  Future<void> deletePhoto(String path) async {
    final file = File(path);
    if (file.existsSync()) await file.delete();
  }

  @override
  Future<void> clear(String requestId) async {
    final dir = await _folder(requestId);
    if (dir.existsSync()) await dir.delete(recursive: true);
  }

  /// Drops photos whose file has gone missing, so the spin never shows a
  /// broken frame. A spin stops at its first missing photo: skipping one in
  /// the middle would put every later photo at the wrong angle.
  static InspectionCapture _withoutMissingFiles(InspectionCapture c) {
    bool exists(String p) => File(p).existsSync();
    List<String> upToFirstMissing(List<String> spin) =>
        spin.takeWhile(exists).toList();
    return c.copyWith(
      exterior: upToFirstMissing(c.exterior),
      interior: upToFirstMissing(c.interior),
      shots: {
        for (final e in c.shots.entries)
          if (exists(e.value)) e.key: e.value,
      },
      damage: [
        for (final d in c.damage)
          if (d.closeUpPath == null || exists(d.closeUpPath!))
            d
          else
            DamageNote(
              id: d.id,
              view: d.view,
              frame: d.frame,
              x: d.x,
              y: d.y,
              title: d.title,
              note: d.note,
              severity: d.severity,
            ),
      ],
    );
  }
}
