import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/bidding.dart';

/// `wallets/{uid}`: `{balance, held}`. A missing document is an empty
/// wallet.
abstract final class WalletModel {
  static Wallet fromMap(Map<String, dynamic>? map) => Wallet(
    balance: (map?['balance'] as num?)?.toInt() ?? 0,
    held: (map?['held'] as num?)?.toInt() ?? 0,
  );
}

/// `bids/{id}`:
/// ```
/// buyerId, type ('single' | 'group'), listingIds: [id] (priority order),
/// deposit, status, wonListingId, createdAt,
/// pendingChoice: {listingId, offerId, deadline} | null
/// ```
abstract final class BidModel {
  static Bid fromMap(String id, Map<String, dynamic> map) {
    final choice = map['pendingChoice'] is Map
        ? Map<String, dynamic>.from(map['pendingChoice'] as Map)
        : null;
    return Bid(
      id: id,
      buyerId: map['buyerId'] as String? ?? '',
      type: BidType.fromName(map['type'] as String?),
      listingIds: map['listingIds'] is List
          ? [for (final v in map['listingIds'] as List) v.toString()]
          : const [],
      deposit: (map['deposit'] as num?)?.toInt() ?? 0,
      status: BidStatus.fromName(map['status'] as String?),
      wonListingId: map['wonListingId'] as String?,
      createdAt: _date(map['createdAt']),
      pendingChoice: choice == null
          ? null
          : PendingChoice(
              listingId: choice['listingId'] as String? ?? '',
              offerId: choice['offerId'] as String? ?? '',
              deadline: _date(choice['deadline']),
            ),
    );
  }

  static Map<String, dynamic> toMap(Bid b) => {
    'buyerId': b.buyerId,
    'type': b.type.name,
    'listingIds': b.listingIds,
    'deposit': b.deposit,
    'status': b.status.name,
    'wonListingId': b.wonListingId,
    'createdAt': Timestamp.fromDate(b.createdAt),
    'pendingChoice': b.pendingChoice == null
        ? null
        : choiceToMap(b.pendingChoice!),
  };

  static Map<String, dynamic> choiceToMap(PendingChoice c) => {
    'listingId': c.listingId,
    'offerId': c.offerId,
    'deadline': Timestamp.fromDate(c.deadline),
  };

  static DateTime _date(Object? value) => switch (value) {
    final Timestamp t => t.toDate(),
    final DateTime d => d,
    _ => DateTime.now(),
  };
}

/// `users/{uid}/activity/{id}`: `{type, title, body, listingId, read,
/// createdAt}`.
abstract final class ActivityModel {
  static ActivityItem fromMap(String id, Map<String, dynamic> map) =>
      ActivityItem(
        id: id,
        type: ActivityType.fromName(map['type'] as String?),
        title: map['title'] as String? ?? '',
        body: map['body'] as String? ?? '',
        listingId: map['listingId'] as String?,
        read: map['read'] as bool? ?? false,
        createdAt: BidModel._date(map['createdAt']),
      );

  /// A new note for [uid]: where to write it and what. Returned rather than
  /// written so the same note can go into a transaction or a batch.
  static (DocumentReference<Map<String, dynamic>>, Map<String, dynamic>) note(
    FirebaseFirestore firestore, {
    required String uid,
    required ActivityType type,
    required String title,
    required String body,
    String? listingId,
  }) {
    final ref = firestore
        .collection('users')
        .doc(uid)
        .collection('activity')
        .doc();
    return (
      ref,
      {
        'type': type.name,
        'title': title,
        'body': body,
        'listingId': listingId,
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      },
    );
  }
}
