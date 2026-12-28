import 'package:bidcar/core/di/injection.dart';
import 'package:bidcar/features/bidding/data/models/bidding_models.dart';
import 'package:bidcar/features/bidding/domain/entities/bidding.dart';
import 'package:bidcar/features/bidding/domain/usecases/bidding_usecases.dart';
import 'package:bidcar/features/bidding/presentation/cubit/bidding_cubits.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';

import 'mocks.dart';

/// A bid for tests.
Bid testBid({
  String id = 'bid-1',
  String buyerId = 'member-1',
  List<String> listingIds = const ['l1'],
  int deposit = 25000,
  BidStatus status = BidStatus.active,
  PendingChoice? pendingChoice,
  String? wonListingId,
}) => Bid(
  id: id,
  buyerId: buyerId,
  type: listingIds.length > 1 ? BidType.group : BidType.single,
  listingIds: listingIds,
  deposit: deposit,
  status: status,
  pendingChoice: pendingChoice,
  wonListingId: wonListingId,
  createdAt: DateTime(2026, 12, 20),
);

/// Registers MyBidsCubit and ActivityCubit backed by [repository], with
/// the given wallet, bids and notes (all empty by default). Returns the
/// repository so tests can stub actions on it.
MockBiddingRepository registerBidding({
  MockBiddingRepository? repository,
  Wallet wallet = const Wallet(balance: 100000),
  List<Bid> bids = const [],
  List<ActivityItem> activity = const [],
}) {
  final r = repository ?? MockBiddingRepository();
  when(() => r.watchWallet(any()))
      .thenAnswer((_) => Stream.value(Right(wallet)));
  when(() => r.watchBids(any())).thenAnswer((_) => Stream.value(Right(bids)));
  when(() => r.watchActivity(any()))
      .thenAnswer((_) => Stream.value(Right(activity)));
  when(
    () => r.settle(
      bidId: any(named: 'bidId'),
      buyerId: any(named: 'buyerId'),
    ),
  ).thenAnswer((_) async => const Right(unit));
  when(() => r.markRead(any(), any()))
      .thenAnswer((_) async => const Right(unit));
  when(() => r.markAllRead(any())).thenAnswer((_) async => const Right(unit));
  sl
    ..registerFactory(
      () => MyBidsCubit(
        watchWallet: WatchWallet(r),
        watchBids: WatchBids(r),
        topUpWallet: TopUpWallet(r),
        createBid: CreateBid(r),
        addToGroup: AddToGroup(r),
        chooseTake: ChooseTake(r),
        chooseKeepWaiting: ChooseKeepWaiting(r),
        settleBid: SettleBid(r),
        completePurchase: CompletePurchase(r),
        backOut: BackOut(r),
      ),
    )
    ..registerFactory(
      () => ActivityCubit(
        watchActivity: WatchActivity(r),
        markRead: MarkActivityRead(r),
        markAllRead: MarkAllActivityRead(r),
      ),
    );
  return r;
}

/// Writes an active bid straight into Firestore, so data tests can place
/// offers without going through deposits.
Future<void> seedBid(
  FakeFirebaseFirestore firestore, {
  required String buyerId,
  required List<String> listingIds,
  String? id,
  int deposit = 25000,
}) {
  final bid = testBid(
    id: id ?? 'bid-$buyerId',
    buyerId: buyerId,
    listingIds: listingIds,
    deposit: deposit,
  );
  return firestore.collection('bids').doc(bid.id).set(BidModel.toMap(bid));
}
