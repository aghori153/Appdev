import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../domain/entities/inspection_request.dart';
import '../../domain/usecases/inspection_usecases.dart';

sealed class RequestsState extends Equatable {
  const RequestsState();

  @override
  List<Object?> get props => [];
}

final class RequestsLoading extends RequestsState {
  const RequestsLoading();
}

final class RequestsLoaded extends RequestsState {
  const RequestsLoaded(this.requests);

  final List<InspectionRequest> requests;

  @override
  List<Object?> get props => [requests];
}

final class RequestsFailure extends RequestsState {
  const RequestsFailure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

/// A live list of inspection requests from Firestore. The member's own
/// requests and the inspector's queue are the same screen logic with a
/// different query, so both use this one cubit.
class RequestsCubit extends Cubit<RequestsState> {
  RequestsCubit(this._source) : super(const RequestsLoading());

  /// The member's requests ("My listings").
  RequestsCubit.mine(WatchMyRequests watch, String sellerId)
    : this(() => watch(sellerId));

  /// Open requests for inspectors.
  RequestsCubit.queue(WatchInspectionQueue watch) : this(watch.call);

  final Stream<Either<Failure, List<InspectionRequest>>> Function() _source;
  StreamSubscription<void>? _subscription;

  void start() {
    emit(const RequestsLoading());
    _subscription?.cancel();
    _subscription = _source().listen((result) {
      emit(
        result.fold(
          (failure) => RequestsFailure(failure.message),
          RequestsLoaded.new,
        ),
      );
    });
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
