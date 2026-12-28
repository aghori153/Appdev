import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../auth/domain/entities/app_user.dart';
import '../../domain/entities/inspection_request.dart';
import '../../domain/usecases/inspection_usecases.dart';

/// Sending the "Request inspection" form.
sealed class RequestFormState extends Equatable {
  const RequestFormState();

  @override
  List<Object?> get props => [];
}

final class RequestFormIdle extends RequestFormState {
  const RequestFormIdle();
}

final class RequestFormSending extends RequestFormState {
  const RequestFormSending();
}

final class RequestFormSent extends RequestFormState {
  const RequestFormSent(this.requestId);

  final String requestId;

  @override
  List<Object?> get props => [requestId];
}

final class RequestFormFailure extends RequestFormState {
  const RequestFormFailure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

class RequestInspectionCubit extends Cubit<RequestFormState> {
  RequestInspectionCubit({required this._requestInspection})
    : super(const RequestFormIdle());

  final RequestInspection _requestInspection;

  Future<void> submit({
    required AppUser seller,
    required CarDetails car,
  }) async {
    // A second tap while the first is on its way would create two requests.
    if (state is RequestFormSending) return;
    emit(const RequestFormSending());
    final result = await _requestInspection(
      sellerId: seller.uid,
      sellerName: seller.name,
      car: car,
    );
    emit(
      result.fold((f) => RequestFormFailure(f.message), RequestFormSent.new),
    );
  }
}

/// An inspector taking a request from the queue.
class ClaimState extends Equatable {
  const ClaimState({this.claimingId, this.claimed, this.error});

  /// The request being claimed right now (its button shows a spinner).
  final String? claimingId;

  /// Set once a claim succeeds; the page opens the capture screen.
  final InspectionRequest? claimed;
  final String? error;

  @override
  List<Object?> get props => [claimingId, claimed, error];
}

class ClaimCubit extends Cubit<ClaimState> {
  ClaimCubit({required this._claimInspection}) : super(const ClaimState());

  final ClaimInspection _claimInspection;

  Future<void> claim({
    required InspectionRequest request,
    required AppUser inspector,
  }) async {
    if (state.claimingId != null) return;
    emit(ClaimState(claimingId: request.id));
    final result = await _claimInspection(
      requestId: request.id,
      inspectorId: inspector.uid,
      inspectorName: inspector.name,
    );
    emit(
      result.fold(
        (f) => ClaimState(error: f.message),
        (claimed) => ClaimState(claimed: claimed),
      ),
    );
  }

  /// After the page has acted on [ClaimState.claimed] or shown the error.
  void acknowledge() => emit(const ClaimState());
}
