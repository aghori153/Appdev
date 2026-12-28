import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bidcar/features/inspection/data/services/file_capture_draft_store.dart';
import 'package:bidcar/features/inspection/data/services/supabase_photo_storage.dart';
import 'package:bidcar/features/inspection/domain/entities/inspection_capture.dart';
import 'package:bidcar/features/inspection/domain/usecases/publish_inspection.dart';
import 'package:bidcar/features/listings/domain/entities/damage_hotspot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase/supabase.dart';

void main() {
  group('SupabasePhotoStorage', () {
    late List<http.Request> sent;

    SupabasePhotoStorage storageReplying(int status, Object body) {
      sent = [];
      final client = SupabaseClient(
        'https://demo.supabase.co',
        'sb_publishable_test',
        accessToken: () async => 'firebase-token',
        httpClient: MockClient((request) async {
          sent.add(request);
          return http.Response(jsonEncode(body), status);
        }),
      );
      return SupabasePhotoStorage(client: client);
    }

    final bytes = Uint8List.fromList([1, 2, 3]);

    test(
      'uploads to cars/<listing>/<key>.jpg with the Firebase token',
      () async {
        final storage = storageReplying(200, {'Key': 'listings/cars/l1/a.jpg'});

        final url = await storage.upload(
          listingId: 'l1',
          key: 'a',
          bytes: bytes,
        );

        expect(
          url,
          'https://demo.supabase.co/storage/v1/object/public/listings/cars/l1/a.jpg',
        );
        final request = sent.single;
        expect(request.url.path, '/storage/v1/object/listings/cars/l1/a.jpg');
        expect(request.headers['Authorization'], 'Bearer firebase-token');
        expect(request.headers['apikey'], 'sb_publishable_test');
        // Sent as a multipart form; the photo part says it's a JPEG.
        expect(request.body, contains('image/jpeg'));
      },
    );

    test('an upload that already exists counts as done', () async {
      final storage = storageReplying(400, {
        'statusCode': '409',
        'error': 'Duplicate',
        'message': 'The resource already exists',
      });

      final url = await storage.upload(listingId: 'l1', key: 'a', bytes: bytes);

      expect(url, endsWith('/cars/l1/a.jpg'));
    });

    test('a refused upload throws PhotoUploadDenied', () async {
      final storage = storageReplying(400, {
        'statusCode': '403',
        'error': 'Unauthorized',
        'message': 'new row violates row-level security policy',
      });

      expect(
        () => storage.upload(listingId: 'l1', key: 'a', bytes: bytes),
        throwsA(isA<PhotoUploadDenied>()),
      );
    });

    test('a server error is passed on to be retried', () async {
      final storage = storageReplying(500, {
        'statusCode': '500',
        'error': 'Internal',
        'message': 'Something broke',
      });

      expect(
        () => storage.upload(listingId: 'l1', key: 'a', bytes: bytes),
        throwsA(isA<StorageException>()),
      );
    });
  });

  group('FileCaptureDraftStore', () {
    late Directory root;
    late FileCaptureDraftStore store;

    setUp(() async {
      root = await Directory.systemTemp.createTemp('bidcar_drafts');
      store = FileCaptureDraftStore(root: () async => root);
    });

    tearDown(() => root.delete(recursive: true));

    Future<String> cameraPhoto(String name) async {
      final file = File('${root.path}/$name');
      await file.writeAsBytes([1, 2, 3]);
      return file.path;
    }

    test(
      'keepPhoto moves the photo into the draft with a unique name',
      () async {
        final a = await store.keepPhoto(
          'r1',
          'ext',
          await cameraPhoto('a.jpg'),
        );
        final b = await store.keepPhoto(
          'r1',
          'ext',
          await cameraPhoto('b.jpg'),
        );

        expect(a, contains('/drafts/r1/ext_'));
        expect(a, isNot(b));
        expect(File(a).existsSync(), isTrue);
        expect(File('${root.path}/a.jpg').existsSync(), isFalse);
      },
    );

    test('save then load gives the same capture back', () async {
      final ext = [
        for (var i = 0; i < 3; i++)
          await store.keepPhoto('r1', 'ext', await cameraPhoto('$i.jpg')),
      ];
      final shot = await store.keepPhoto(
        'r1',
        'shot_boot',
        await cameraPhoto('s.jpg'),
      );
      final capture = InspectionCapture(
        requestId: 'r1',
        exterior: ext,
        shots: {InteriorShot.boot: shot},
        damage: const [
          DamageNote(
            id: 'd1',
            view: SpinView.exterior,
            frame: 2,
            x: .25,
            y: .75,
            title: 'Dent',
            note: 'Small',
            severity: DamageSeverity.major,
          ),
        ],
        uploaded: const {'ext_1': 'https://cdn/1.jpg'},
      );

      await store.save(capture);
      final loaded = await store.load('r1');

      expect(loaded, capture);
    });

    test('the manifest keeps file names only, not full paths', () async {
      final ext = await store.keepPhoto(
        'r1',
        'ext',
        await cameraPhoto('a.jpg'),
      );
      await store.save(InspectionCapture(requestId: 'r1', exterior: [ext]));

      final manifest = File('${root.path}/drafts/r1/draft.json');
      expect(manifest.readAsStringSync(), isNot(contains(root.path)));
    });

    test('a spin stops at its first missing photo', () async {
      final ext = [
        for (var i = 0; i < 4; i++)
          await store.keepPhoto('r1', 'ext', await cameraPhoto('$i.jpg')),
      ];
      await store.save(InspectionCapture(requestId: 'r1', exterior: ext));
      await store.deletePhoto(ext[2]);

      final loaded = await store.load('r1');

      expect(loaded!.exterior, ext.sublist(0, 2));
    });

    test('no draft loads as null, and clear removes everything', () async {
      expect(await store.load('r1'), isNull);

      final ext = await store.keepPhoto(
        'r1',
        'ext',
        await cameraPhoto('a.jpg'),
      );
      await store.save(InspectionCapture(requestId: 'r1', exterior: [ext]));
      await store.clear('r1');

      expect(File(ext).existsSync(), isFalse);
      expect(await store.load('r1'), isNull);
    });
  });
}
