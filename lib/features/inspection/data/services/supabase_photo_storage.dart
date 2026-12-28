import 'dart:typed_data';

import 'package:supabase/supabase.dart';

import '../../../../core/supabase/supabase_config.dart';
import '../../domain/services/photo_services.dart';
import '../../domain/usecases/publish_inspection.dart';

/// Uploads listing photos to the public Supabase Storage bucket.
class SupabasePhotoStorage implements PhotoStorage {
  SupabasePhotoStorage({
    required this._client,
    this.bucket = SupabaseConfig.bucket,
  });

  final SupabaseClient _client;
  final String bucket;

  @override
  Future<String> upload({
    required String listingId,
    required String key,
    required Uint8List bytes,
  }) async {
    final path = 'cars/$listingId/$key.jpg';
    final files = _client.storage.from(bucket);
    try {
      await files.uploadBinary(
        path,
        bytes,
        fileOptions: const FileOptions(
          contentType: 'image/jpeg',
          // A photo never changes once uploaded (a retake gets a new name),
          // so phones and the CDN may cache it for a year.
          cacheControl: '31536000',
        ),
      );
    } on StorageException catch (e) {
      // A retry after a lost response: the file is already there. Our rule
      // forbids overwriting, so treat "already exists" as done.
      if (!_alreadyExists(e)) {
        if (_refused(e)) throw PhotoUploadDenied(e.message);
        rethrow;
      }
    }
    return files.getPublicUrl(path);
  }

  static bool _alreadyExists(StorageException e) =>
      e.statusCode == '409' || e.error == 'Duplicate';

  /// Not signed in, a token Supabase doesn't trust, or the storage rule
  /// said no.
  static bool _refused(StorageException e) =>
      e.statusCode == '401' ||
      e.statusCode == '403' ||
      e.message.toLowerCase().contains('jwt');
}
