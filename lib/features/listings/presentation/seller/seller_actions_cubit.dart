import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../auth/domain/entities/app_user.dart';
import '../../../inspection/domain/usecases/inspection_usecases.dart';
import '../../domain/entities/listing.dart';
import '../../domain/usecases/listing_usecases.dart';

sealed class SellerActionState extends Equatable {
  const SellerActionState();

  @override
  List<Object?> get props => [];
}

final class SellerActionIdle extends SellerActionState {
  const SellerActionIdle();
}

final class SellerActionBusy extends SellerActionState {
  const SellerActionBusy();
}

final class SellerActionDone extends SellerActionState {
  const SellerActionDone(this.message);

  /// What to tell the seller ("Bidding is open again...").
  final String message;

  @override
  List<Object?> get props => [message];
}

final class SellerActionFailure extends SellerActionState {
  const SellerActionFailure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

/// What a seller does when a bidding window has closed: open a new one
/// (maybe at a lower price), or, after the free renewals, ask for a
/// re-inspection.
class SellerActionsCubit extends Cubit<SellerActionState> {
  SellerActionsCubit({
    required this._renewBidding,
    required this._requestReinspection,
  }) : super(const SellerActionIdle());

  final RenewBidding _renewBidding;
  final RequestReinspection _requestReinspection;

  Future<void> renew({
    required Listing listing,
    required AppUser seller,
    int? newAskingPrice,
  }) async {
    if (state is SellerActionBusy) return;
    emit(const SellerActionBusy());
    final result = await _renewBidding(
      listingId: listing.id,
      sellerId: seller.uid,
      newAskingPrice: newAskingPrice == listing.askingPrice
          ? null
          : newAskingPrice,
    );
    emit(
      result.fold(
        (f) => SellerActionFailure(f.message),
        (_) => const SellerActionDone(
          'Bidding is open again for 7 days. Earlier bidders can offer again.',
        ),
      ),
    );
  }

  Future<void> reinspect({
    required Listing listing,
    required AppUser seller,
  }) async {
    if (state is SellerActionBusy) return;
    emit(const SellerActionBusy());
    final result = await _requestReinspection(
      listingId: listing.id,
      sellerId: seller.uid,
      sellerName: seller.name,
    );
    emit(
      result.fold(
        (f) => SellerActionFailure(f.message),
        (_) => const SellerActionDone(
          'Re-inspection requested. An inspector will call you to set a time.',
        ),
      ),
    );
  }
}
