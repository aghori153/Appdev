import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/utils/clock.dart';
import '../../../listings/domain/bidding_window.dart';
import '../../../listings/domain/entities/listing.dart';
import '../../../listings/domain/usecases/listing_usecases.dart';
import '../../domain/bid_rules.dart';
import '../../domain/entities/bidding.dart';

class GroupBuilderState extends Equatable {
  const GroupBuilderState({
    this.loading = true,
    this.candidates = const [],
    this.selected = const [],
    this.notice,
  });

  final bool loading;

  /// Cars the buyer can put in a group: the one they started from, then
  /// their saved cars that are still open and not already in a bid.
  final List<Listing> candidates;

  /// Chosen cars, highest priority first.
  final List<String> selected;

  /// A one-off note, e.g. "A group holds 3 cars at most".
  final String? notice;

  List<Listing> get selectedCars => [
    for (final id in selected) candidates.firstWhere((c) => c.id == id),
  ];

  int get deposit => BidRules.depositForCars(selectedCars);

  GroupBuilderState copyWith({
    bool? loading,
    List<Listing>? candidates,
    List<String>? selected,
    String? Function()? notice,
  }) => GroupBuilderState(
    loading: loading ?? this.loading,
    candidates: candidates ?? this.candidates,
    selected: selected ?? this.selected,
    notice: notice != null ? notice() : this.notice,
  );

  @override
  List<Object?> get props => [loading, candidates, selected, notice];
}

/// Picking 2 or 3 cars for a group and putting them in order.
class GroupBuilderCubit extends Cubit<GroupBuilderState> {
  GroupBuilderCubit({
    required this._watchLiveListings,
    this._clock = const Clock(),
  }) : super(const GroupBuilderState());

  final WatchLiveListings _watchLiveListings;
  final Clock _clock;

  Future<void> load({
    required String startId,
    required String buyerId,
    required Set<String> favouriteIds,
    required List<Bid> activeBids,
  }) async {
    final first = await _watchLiveListings().first;
    final all = first.getOrElse((_) => const <Listing>[]);
    final now = _clock.now();
    bool usable(Listing l) =>
        BidRules.checkCar(
          car: l,
          buyerId: buyerId,
          activeBids: activeBids,
          now: now,
        ) ==
        null;
    final start = all.where((l) => l.id == startId && usable(l));
    final saved = all.where(
      (l) => l.id != startId && favouriteIds.contains(l.id) && usable(l),
    );
    final candidates = [...start, ...saved]
      ..sort((a, b) {
        if (a.id == startId) return -1;
        if (b.id == startId) return 1;
        return a.windowEndsAt.compareTo(b.windowEndsAt);
      });
    emit(
      GroupBuilderState(
        loading: false,
        candidates: candidates,
        selected: [if (start.isNotEmpty) startId],
      ),
    );
  }

  void toggle(String id) {
    final selected = [...state.selected];
    if (selected.contains(id)) {
      selected.remove(id);
    } else if (selected.length >= BidRules.maxGroupCars) {
      emit(state.copyWith(notice: () => 'A group holds 3 cars at most.'));
      return;
    } else {
      selected.add(id);
    }
    emit(state.copyWith(selected: selected, notice: () => null));
  }

  /// Drag-and-drop: the car at [oldIndex] moves to [newIndex] (its place
  /// once it has been taken out of the list).
  void reorder(int oldIndex, int newIndex) {
    final selected = [...state.selected];
    final id = selected.removeAt(oldIndex);
    selected.insert(newIndex.clamp(0, selected.length), id);
    emit(state.copyWith(selected: selected));
  }

  /// Whether [id] is still taking offers (for showing a closed badge).
  bool isOpen(Listing l) => BiddingWindow.takesOffers(l, _clock.now());

  void clearNotice() => emit(state.copyWith(notice: () => null));
}
