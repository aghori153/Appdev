import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../domain/bid_rules.dart';
import '../../domain/entities/bidding.dart';
import '../../domain/usecases/bidding_usecases.dart';

class MyBidsState extends Equatable {
  const MyBidsState({
    this.loading = true,
    this.wallet = const Wallet(),
    this.bids = const [],
    this.busy = false,
    this.error,
    this.message,
  });

  final bool loading;
  final Wallet wallet;

  /// Newest first, every status.
  final List<Bid> bids;

  /// An action is on its way (buttons wait).
  final bool busy;
  final String? error;

  /// Something to tell the buyer once, e.g. after taking a car.
  final String? message;

  List<Bid> get active => [
    for (final b in bids)
      if (b.status == BidStatus.active) b,
  ];

  Bid? get group => active.where((b) => b.isGroup).firstOrNull;

  /// The active bid that holds [listingId], if any.
  Bid? bidFor(String listingId) =>
      active.where((b) => b.contains(listingId)).firstOrNull;

  MyBidsState copyWith({
    bool? loading,
    Wallet? wallet,
    List<Bid>? bids,
    bool? busy,
    String? Function()? error,
    String? Function()? message,
  }) => MyBidsState(
    loading: loading ?? this.loading,
    wallet: wallet ?? this.wallet,
    bids: bids ?? this.bids,
    busy: busy ?? this.busy,
    error: error != null ? error() : this.error,
    message: message != null ? message() : this.message,
  );

  @override
  List<Object?> get props => [loading, wallet, bids, busy, error, message];
}

/// The buyer's wallet and bids, live, and everything they can do with
/// them: hold a deposit for a single car or a group, add to the group,
/// answer a 24-hour choice, finish or back out of a purchase.
class MyBidsCubit extends Cubit<MyBidsState> {
  MyBidsCubit({
    required this._watchWallet,
    required this._watchBids,
    required this._topUpWallet,
    required this._createBid,
    required this._addToGroup,
    required this._chooseTake,
    required this._chooseKeepWaiting,
    required this._settleBid,
    required this._completePurchase,
    required this._backOut,
  }) : super(const MyBidsState());

  final WatchWallet _watchWallet;
  final WatchBids _watchBids;
  final TopUpWallet _topUpWallet;
  final CreateBid _createBid;
  final AddToGroup _addToGroup;
  final ChooseTake _chooseTake;
  final ChooseKeepWaiting _chooseKeepWaiting;
  final SettleBid _settleBid;
  final CompletePurchase _completePurchase;
  final BackOut _backOut;

  String _uid = '';
  StreamSubscription<void>? _walletSub;
  StreamSubscription<void>? _bidsSub;
  bool _settled = false;

  /// Starts following [uid]'s wallet and bids. With [settle], active bids
  /// are brought up to date once (expired choices, finished cars, deposits
  /// to release): the lazy part of the bidding rules.
  void start(String uid, {bool settle = false}) {
    _uid = uid;
    _walletSub?.cancel();
    _bidsSub?.cancel();
    _walletSub = _watchWallet(uid).listen(
      (r) => r.fold(
        (f) => emit(state.copyWith(error: () => f.message)),
        (w) => emit(state.copyWith(wallet: w)),
      ),
    );
    _bidsSub = _watchBids(uid).listen((r) {
      r.fold(
        (f) => emit(state.copyWith(loading: false, error: () => f.message)),
        (bids) {
          emit(state.copyWith(loading: false, bids: bids));
          if (settle && !_settled) {
            _settled = true;
            for (final b in bids) {
              if (b.status == BidStatus.active) {
                _settleBid(bidId: b.id, buyerId: uid);
              }
            }
          }
        },
      );
    });
  }

  Future<bool> topUp() => _run(
    () => _topUpWallet(_uid, BidRules.demoTopUp),
    'Added Rs 1,00,000 of demo money.',
  );

  /// One car: a single bid. Two or three: a group, highest priority first.
  Future<bool> createBid(List<String> listingIds) =>
      _run(() => _createBid(buyerId: _uid, listingIds: listingIds), null);

  Future<bool> addToGroup(Bid group, String listingId) => _run(
    () => _addToGroup(bidId: group.id, buyerId: _uid, listingId: listingId),
    null,
  );

  Future<bool> take(Bid bid) => _run(
    () => _chooseTake(bidId: bid.id, buyerId: _uid),
    "It's yours. Your offers on the other cars were withdrawn.",
  );

  Future<bool> keepWaiting(Bid bid) => _run(
    () => _chooseKeepWaiting(bidId: bid.id, buyerId: _uid),
    'Done. You are still bidding on the cars you want more.',
  );

  Future<bool> complete(Bid bid) => _run(
    () => _completePurchase(bidId: bid.id, buyerId: _uid),
    'Enjoy the car! The deposit went toward the price.',
  );

  Future<bool> backOut(Bid bid) => _run(
    () => _backOut(bidId: bid.id, buyerId: _uid),
    'You backed out. The deposit went to the seller as agreed.',
  );

  void clearMessages() =>
      emit(state.copyWith(error: () => null, message: () => null));

  Future<bool> _run(
    Future<Either<Failure, Object?>> Function() action,
    String? success,
  ) async {
    if (state.busy) return false;
    emit(state.copyWith(busy: true, error: () => null, message: () => null));
    final result = await action();
    if (isClosed) return result.isRight();
    emit(
      result.fold(
        (f) => state.copyWith(busy: false, error: () => f.message),
        (_) => state.copyWith(busy: false, message: () => success),
      ),
    );
    return result.isRight();
  }

  @override
  Future<void> close() async {
    await _walletSub?.cancel();
    await _bidsSub?.cancel();
    return super.close();
  }
}

class ActivityState extends Equatable {
  const ActivityState({this.loading = true, this.items = const []});

  final bool loading;
  final List<ActivityItem> items;

  int get unread => items.where((i) => !i.read).length;

  @override
  List<Object?> get props => [loading, items];
}

/// The member's Activity inbox, live.
class ActivityCubit extends Cubit<ActivityState> {
  ActivityCubit({
    required this._watchActivity,
    required this._markRead,
    required this._markAllRead,
  }) : super(const ActivityState());

  final WatchActivity _watchActivity;
  final MarkActivityRead _markRead;
  final MarkAllActivityRead _markAllRead;
  String _uid = '';
  StreamSubscription<void>? _sub;

  void start(String uid) {
    _uid = uid;
    _sub?.cancel();
    _sub = _watchActivity(uid).listen(
      (r) => emit(
        ActivityState(loading: false, items: r.getOrElse((_) => state.items)),
      ),
    );
  }

  Future<void> markRead(ActivityItem item) async {
    if (!item.read) await _markRead(_uid, item.id);
  }

  Future<void> markAllRead() => _markAllRead(_uid);

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
