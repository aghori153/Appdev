import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../auth/domain/entities/app_user.dart';
import '../../domain/entities/offer.dart';
import '../../domain/usecases/offer_usecases.dart';

// Watching offers

sealed class OffersState extends Equatable {
  const OffersState();

  @override
  List<Object?> get props => [];
}

final class OffersLoading extends OffersState {
  const OffersLoading();
}

final class OffersLoaded extends OffersState {
  const OffersLoaded(this.offers);

  /// Highest first.
  final List<Offer> offers;

  @override
  List<Object?> get props => [offers];
}

final class OffersFailure extends OffersState {
  const OffersFailure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

/// Every offer on one listing, live.
class OffersCubit extends Cubit<OffersState> {
  OffersCubit({required this._watchOffers}) : super(const OffersLoading());

  final WatchOffers _watchOffers;
  StreamSubscription<void>? _subscription;

  void watch(String listingId) {
    emit(const OffersLoading());
    _subscription?.cancel();
    _subscription = _watchOffers(listingId).listen(
      (result) =>
          emit(result.fold((f) => OffersFailure(f.message), OffersLoaded.new)),
    );
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}

// Placing an offer

sealed class PlaceOfferState extends Equatable {
  const PlaceOfferState();

  @override
  List<Object?> get props => [];
}

final class PlaceOfferIdle extends PlaceOfferState {
  const PlaceOfferIdle();
}

final class PlaceOfferSending extends PlaceOfferState {
  const PlaceOfferSending(this.amount);

  final int amount;

  @override
  List<Object?> get props => [amount];
}

final class PlaceOfferSent extends PlaceOfferState {
  const PlaceOfferSent(this.offer);

  final Offer offer;

  @override
  List<Object?> get props => [offer];
}

final class PlaceOfferFailure extends PlaceOfferState {
  const PlaceOfferFailure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

/// Sends one offer. No optimistic update: the buyer only hears "your offer
/// is in" once the server has checked it beats the top offer.
class PlaceOfferCubit extends Cubit<PlaceOfferState> {
  PlaceOfferCubit({required this._placeOffer}) : super(const PlaceOfferIdle());

  final PlaceOffer _placeOffer;

  Future<void> place({
    required String listingId,
    required AppUser buyer,
    required int amount,
  }) async {
    // A double tap must not send two offers.
    if (state is PlaceOfferSending) return;
    emit(PlaceOfferSending(amount));
    final result = await _placeOffer(
      listingId: listingId,
      buyerId: buyer.uid,
      buyerName: buyer.name,
      amount: amount,
    );
    emit(result.fold((f) => PlaceOfferFailure(f.message), PlaceOfferSent.new));
  }

  /// Back to typing after a failure.
  void reset() => emit(const PlaceOfferIdle());
}

// Accepting an offer

class AcceptOfferState extends Equatable {
  const AcceptOfferState({this.acceptingId, this.accepted, this.error});

  final String? acceptingId;

  /// Set once the sale went through.
  final Offer? accepted;
  final String? error;

  @override
  List<Object?> get props => [acceptingId, accepted, error];
}

class AcceptOfferCubit extends Cubit<AcceptOfferState> {
  AcceptOfferCubit({required this._acceptOffer})
    : super(const AcceptOfferState());

  final AcceptOffer _acceptOffer;

  Future<void> accept({required Offer offer, required AppUser seller}) async {
    if (state.acceptingId != null) return;
    emit(AcceptOfferState(acceptingId: offer.id));
    final result = await _acceptOffer(
      listingId: offer.listingId,
      offerId: offer.id,
      sellerId: seller.uid,
    );
    emit(
      result.fold(
        (f) => AcceptOfferState(error: f.message),
        (_) => AcceptOfferState(accepted: offer),
      ),
    );
  }
}
