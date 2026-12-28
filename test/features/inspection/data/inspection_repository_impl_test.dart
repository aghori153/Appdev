import 'package:bidcar/core/error/failures.dart';
import 'package:bidcar/features/inspection/data/datasources/inspection_remote_data_source.dart';
import 'package:bidcar/features/inspection/data/models/inspection_request_model.dart';
import 'package:bidcar/features/inspection/data/repositories/inspection_repository_impl.dart';
import 'package:bidcar/features/inspection/domain/entities/inspection_request.dart';
import 'package:bidcar/features/listings/data/models/listing_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';

import '../../../helpers/inspection_fakes.dart';
import '../../../helpers/test_listings.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late InspectionRepositoryImpl repository;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    repository = InspectionRepositoryImpl(
      InspectionRemoteDataSource(firestore: firestore),
    );
  });

  CollectionReference<Map<String, dynamic>> requests() =>
      firestore.collection('inspectionRequests');

  /// Writes a request straight into Firestore with a known date.
  Future<void> seed(
    String id, {
    required DateTime createdAt,
    InspectionStatus status = InspectionStatus.pending,
    String sellerId = 'member-1',
    String? inspectorId,
    String? inspectorName,
  }) {
    return requests().doc(id).set({
      ...InspectionRequestModel.newRequest(
        sellerId: sellerId,
        sellerName: 'Ali Khan',
        car: testCar,
      ),
      'createdAt': Timestamp.fromDate(createdAt),
      'status': status.name,
      'inspectorId': inspectorId,
      'inspectorName': inspectorName,
    });
  }

  T right<T>(Either<Failure, T> e) => e.getRight().toNullable() as T;

  group('InspectionRequestModel', () {
    test('reads every car field back', () async {
      await seed('r1', createdAt: DateTime(2026, 12, 1));
      final doc = await requests().doc('r1').get();
      final request = InspectionRequestModel.fromMap(doc.id, doc.data()!);

      expect(request.car, testCar);
      expect(request.sellerName, 'Ali Khan');
      expect(request.status, InspectionStatus.pending);
      expect(request.createdAt, DateTime(2026, 12, 1));
    });

    test('a missing date reads as now rather than crashing', () {
      final request = InspectionRequestModel.fromMap('x', const {});
      expect(
        request.createdAt.difference(DateTime.now()).inSeconds.abs(),
        lessThan(5),
      );
    });
  });

  test('requestInspection stores a pending request for the seller', () async {
    final id = right(
      await repository.requestInspection(
        sellerId: 'member-1',
        sellerName: 'Ali Khan',
        car: testCar,
      ),
    );

    final doc = await requests().doc(id).get();
    expect(doc.data()!['status'], 'pending');
    expect(doc.data()!['sellerId'], 'member-1');
    expect(doc.data()!['car']['phone'], '0300 1234567');
  });

  test(
    "watchMyRequests shows only the member's requests, newest first",
    () async {
      await seed('old', createdAt: DateTime(2026, 12, 1));
      await seed('new', createdAt: DateTime(2026, 12, 5));
      await seed('theirs', createdAt: DateTime(2026, 12, 3), sellerId: 'x');

      final list = right(await repository.watchMyRequests('member-1').first);

      expect(list.map((r) => r.id), ['new', 'old']);
    },
  );

  test('watchQueue shows open requests only, oldest first', () async {
    await seed('b', createdAt: DateTime(2026, 12, 5));
    await seed(
      'a',
      createdAt: DateTime(2026, 12, 1),
      status: InspectionStatus.inProgress,
      inspectorId: 'inspector-1',
    );
    await seed(
      'done',
      createdAt: DateTime(2026, 11, 1),
      status: InspectionStatus.published,
    );

    final list = right(await repository.watchQueue().first);

    expect(list.map((r) => r.id), ['a', 'b']);
  });

  test('getRequest fails with NotFound for a missing request', () async {
    final result = await repository.getRequest('nope');
    expect(result.getLeft().toNullable(), isA<NotFoundFailure>());
  });

  group('claim', () {
    test('marks the request as being inspected by this inspector', () async {
      await seed('r1', createdAt: DateTime(2026, 12, 1));

      final claimed = right(
        await repository.claim(
          requestId: 'r1',
          inspectorId: 'inspector-1',
          inspectorName: 'Omar',
        ),
      );

      expect(claimed.status, InspectionStatus.inProgress);
      expect(claimed.inspectorName, 'Omar');
      final doc = await requests().doc('r1').get();
      expect(doc.data()!['inspectorId'], 'inspector-1');
      expect(doc.data()!['status'], 'inProgress');
    });

    test("can't take a request another inspector holds", () async {
      await seed(
        'r1',
        createdAt: DateTime(2026, 12, 1),
        status: InspectionStatus.inProgress,
        inspectorId: 'inspector-2',
        inspectorName: 'Bilal',
      );

      final result = await repository.claim(
        requestId: 'r1',
        inspectorId: 'inspector-1',
        inspectorName: 'Omar',
      );

      final failure = result.getLeft().toNullable();
      expect(failure, isA<ValidationFailure>());
      expect(failure!.message, 'Bilal is already inspecting this car.');
      final doc = await requests().doc('r1').get();
      expect(doc.data()!['inspectorId'], 'inspector-2');
    });

    test('the same inspector can take it again to resume', () async {
      await seed(
        'r1',
        createdAt: DateTime(2026, 12, 1),
        status: InspectionStatus.inProgress,
        inspectorId: 'inspector-1',
      );

      final result = await repository.claim(
        requestId: 'r1',
        inspectorId: 'inspector-1',
        inspectorName: 'Omar',
      );

      expect(result.isRight(), isTrue);
    });

    test("a published request can't be taken", () async {
      await seed(
        'r1',
        createdAt: DateTime(2026, 12, 1),
        status: InspectionStatus.published,
      );

      final result = await repository.claim(
        requestId: 'r1',
        inspectorId: 'inspector-1',
        inspectorName: 'Omar',
      );

      expect(result.getLeft().toNullable()?.message, contains('published'));
    });
  });

  test('publish creates the listing and closes the request together', () async {
    await seed(
      'r1',
      createdAt: DateTime(2026, 12, 1),
      status: InspectionStatus.inProgress,
      inspectorId: 'inspector-1',
    );
    final listing = testListing(id: 'r1');

    final result = await repository.publish(requestId: 'r1', listing: listing);

    expect(result, const Right<Failure, Unit>(unit));
    final listingDoc = await firestore.collection('listings').doc('r1').get();
    expect(ListingModel.fromMap('r1', listingDoc.data()!), listing);
    final requestDoc = await requests().doc('r1').get();
    expect(requestDoc.data()!['status'], 'published');
    expect(right(await repository.watchQueue().first), isEmpty);
  });
}
