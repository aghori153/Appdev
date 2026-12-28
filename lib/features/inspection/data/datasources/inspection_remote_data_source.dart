import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../listings/data/models/listing_model.dart';
import '../../../listings/domain/entities/listing.dart';
import '../../domain/entities/inspection_request.dart';
import '../models/inspection_request_model.dart';

/// A business rule stopped the action (another inspector got there first).
/// The message is safe to show.
class InspectionRuleException implements Exception {
  const InspectionRuleException(this.message);

  final String message;

  @override
  String toString() => 'InspectionRuleException: $message';
}

/// Reads and writes `inspectionRequests`. Throws Firebase exceptions as-is;
/// the repository turns them into Failures.
class InspectionRemoteDataSource {
  InspectionRemoteDataSource({required this._firestore});

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _requests =>
      _firestore.collection('inspectionRequests');

  Future<String> create({
    required String sellerId,
    required String sellerName,
    required CarDetails car,
  }) async {
    final doc = _requests.doc();
    await doc.set(
      InspectionRequestModel.newRequest(
        sellerId: sellerId,
        sellerName: sellerName,
        car: car,
      ),
    );
    return doc.id;
  }

  /// Sorted in Dart, so Firestore needs no composite index.
  Stream<List<InspectionRequest>> watchBySeller(String sellerId) {
    return _requests
        .where('sellerId', isEqualTo: sellerId)
        .snapshots()
        .map(
          (s) =>
              _toRequests(s)
                ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
        );
  }

  Stream<List<InspectionRequest>> watchOpen() {
    return _requests
        .where(
          'status',
          whereIn: [
            InspectionStatus.pending.name,
            InspectionStatus.inProgress.name,
          ],
        )
        .snapshots()
        .map(
          (s) =>
              _toRequests(s)
                ..sort((a, b) => a.createdAt.compareTo(b.createdAt)),
        );
  }

  Future<InspectionRequest?> get(String id) async {
    final doc = await _requests.doc(id).get();
    final data = doc.data();
    return data == null ? null : InspectionRequestModel.fromMap(doc.id, data);
  }

  /// A transaction: read the request, check nobody else has it, then write.
  /// If another inspector changes the document between our read and our
  /// write, Firestore throws our write away and runs this function again,
  /// so the check always sees the latest data.
  Future<InspectionRequest> claim({
    required String requestId,
    required String inspectorId,
    required String inspectorName,
  }) {
    final ref = _requests.doc(requestId);
    return _firestore.runTransaction((tx) async {
      final snapshot = await tx.get(ref);
      final data = snapshot.data();
      if (data == null) {
        throw const InspectionRuleException('This request no longer exists.');
      }
      final request = InspectionRequestModel.fromMap(snapshot.id, data);
      if (request.status == InspectionStatus.published) {
        throw const InspectionRuleException('This car is already published.');
      }
      final holder = request.inspectorId;
      if (holder != null && holder != inspectorId) {
        throw InspectionRuleException(
          '${request.inspectorName ?? 'Another inspector'} is already '
          'inspecting this car.',
        );
      }
      tx.update(ref, {
        'status': InspectionStatus.inProgress.name,
        'inspectorId': inspectorId,
        'inspectorName': inspectorName,
      });
      return InspectionRequest(
        id: request.id,
        sellerId: request.sellerId,
        sellerName: request.sellerName,
        car: request.car,
        createdAt: request.createdAt,
        status: InspectionStatus.inProgress,
        inspectorId: inspectorId,
        inspectorName: inspectorName,
      );
    });
  }

  /// A batch: both writes are applied together or not at all, so there is
  /// never a live listing whose request still says "being inspected".
  Future<void> publish({required String requestId, required Listing listing}) {
    final batch = _firestore.batch()
      ..set(
        _firestore.collection('listings').doc(listing.id),
        ListingModel.toMap(listing),
      )
      ..update(_requests.doc(requestId), {
        'status': InspectionStatus.published.name,
      });
    return batch.commit();
  }

  static List<InspectionRequest> _toRequests(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) => [
    for (final doc in snapshot.docs)
      InspectionRequestModel.fromMap(doc.id, doc.data()),
  ];
}
