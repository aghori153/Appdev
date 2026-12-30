import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../auth/data/models/app_user_model.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/domain/entities/user_role.dart';
import '../../../bidding/data/models/bidding_models.dart';
import '../../../bidding/domain/entities/bidding.dart';
import '../../../inspection/domain/entities/inspection_request.dart';
import '../../../listings/data/models/listing_model.dart';
import '../../../listings/domain/entities/listing.dart';
import '../services/staff_login_creator.dart';

/// A rule stopped a manager's action. Safe to show.
class ManagementRuleException implements Exception {
  const ManagementRuleException(this.message);

  final String message;

  @override
  String toString() => 'ManagementRuleException: $message';
}

/// The manager's reads and writes. Throws Firebase exceptions as-is; the
/// repository turns them into Failures. Keep the writes in step with
/// `rules/test/app.js`.
class ManagementRemoteDataSource {
  ManagementRemoteDataSource({
    required this._firestore,
    this._logins = const StaffLoginCreator(),
  });

  final FirebaseFirestore _firestore;
  final StaffLoginCreator _logins;

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');

  CollectionReference<Map<String, dynamic>> get _requests =>
      _firestore.collection('inspectionRequests');

  /// Everyone with [role], sorted by name in Dart. Members are found by
  /// leaving staff out rather than by `role == 'user'`, so accounts from
  /// before roles were merged ("buyer", "seller") still show up.
  Stream<List<AppUser>> watchPeople(UserRole role) {
    final query = role == UserRole.user
        ? _users
        : _users.where('role', isEqualTo: role.name);
    return query.snapshots().map(
      (s) =>
          [
            for (final doc in s.docs)
              AppUserModel.fromMap(doc.id, doc.data()).toEntity(),
          ].where((u) => u.role == role).toList()..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          ),
    );
  }

  /// The profile is written by the manager's own session: the rules let a
  /// manager add an inspector, and let nobody sign themselves up as one.
  Future<void> createInspector({
    required String managerId,
    required String name,
    required String email,
    required String password,
  }) => _logins.create(
    email: email,
    password: password,
    saveProfile: (uid) => _users.doc(uid).set({
      'email': email,
      'name': name,
      'role': UserRole.inspector.name,
      'createdAt': FieldValue.serverTimestamp(),
      'mustChangePassword': true,
      'createdBy': managerId,
    }),
  );

  /// One batch, so an inspector is never deactivated while still holding
  /// cars nobody else can take.
  Future<void> setSuspended({
    required String uid,
    required bool suspended,
    String? reason,
  }) async {
    final hasReason = suspended && reason != null && reason.isNotEmpty;
    final batch = _firestore.batch()
      ..update(_users.doc(uid), {
        'suspended': suspended,
        'suspendedReason': hasReason ? reason : null,
      });
    if (suspended) {
      final held = await _requests.where('inspectorId', isEqualTo: uid).get();
      for (final doc in held.docs) {
        if (doc.data()['status'] == InspectionStatus.published.name) continue;
        batch.update(doc.reference, _assignment(null));
      }
    }
    await batch.commit();
  }

  /// A transaction, because the inspector may publish the car while the
  /// manager is choosing someone else.
  Future<void> assign({required String requestId, AppUser? inspector}) {
    final ref = _requests.doc(requestId);
    return _firestore.runTransaction((tx) async {
      final data = (await tx.get(ref)).data();
      if (data == null) {
        throw const ManagementRuleException('This request no longer exists.');
      }
      if (data['status'] == InspectionStatus.published.name) {
        throw const ManagementRuleException('This car is already published.');
      }
      tx.update(ref, _assignment(inspector));
    });
  }

  /// Waiting again, until the new inspector starts it.
  static Map<String, dynamic> _assignment(AppUser? inspector) => {
    'status': InspectionStatus.pending.name,
    'inspectorId': inspector?.uid,
    'inspectorName': inspector?.name,
  };

  /// Takes a car down and tells its seller, together. Buyers' deposits on
  /// it are released as usual, when they next open My offers.
  Future<void> takeDown({required String listingId, required String reason}) {
    final ref = _firestore.collection('listings').doc(listingId);
    return _firestore.runTransaction((tx) async {
      final data = (await tx.get(ref)).data();
      if (data == null) {
        throw const ManagementRuleException('This car is no longer listed.');
      }
      final listing = ListingModel.fromMap(listingId, data);
      if (listing.status == ListingStatus.sold) {
        throw const ManagementRuleException('This car is already sold.');
      }
      if (listing.status == ListingStatus.withdrawn) {
        throw const ManagementRuleException('This car is already off BidCar.');
      }
      if (listing.reservedUntil != null) {
        throw const ManagementRuleException(
          'A buyer has 24 hours to take this car. Try again after that.',
        );
      }
      tx.update(ref, {
        'status': ListingStatus.withdrawn.name,
        'takenDownReason': reason,
      });
      final (noteRef, note) = ActivityModel.note(
        _firestore,
        uid: listing.sellerId,
        type: ActivityType.takenDown,
        title: 'Your ${listing.title} was taken down',
        body: 'Reason: $reason',
        listingId: listingId,
      );
      tx.set(noteRef, note);
    });
  }
}
