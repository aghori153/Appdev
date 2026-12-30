import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/error/failures.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/domain/entities/user_role.dart';
import '../../domain/entities/new_inspector.dart';
import '../../domain/usecases/management_usecases.dart';

/// A live list of people. [people] is null until the first answer.
class PeopleState extends Equatable {
  const PeopleState({this.people, this.error});

  final List<AppUser>? people;
  final String? error;

  @override
  List<Object?> get props => [people, error];
}

/// Inspectors or members, whichever [role] is asked for.
class PeopleCubit extends Cubit<PeopleState> {
  PeopleCubit({required this._watchPeople, required this._role})
    : super(const PeopleState());

  final WatchPeople _watchPeople;
  final UserRole _role;
  StreamSubscription<void>? _subscription;

  void start() {
    emit(const PeopleState());
    _subscription?.cancel();
    _subscription = _watchPeople(_role).listen(
      (result) => emit(
        result.fold(
          (failure) => PeopleState(error: failure.message),
          (people) => PeopleState(people: people),
        ),
      ),
    );
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}

/// [busyId] is the person, request or car being changed; [message] is
/// shown once, then cleared with [ManagerActionsCubit.acknowledge].
class ManagerActionsState extends Equatable {
  const ManagerActionsState({this.busyId, this.message});

  final String? busyId;
  final String? message;

  @override
  List<Object?> get props => [busyId, message];
}

/// The manager's one-tap actions. The lists are live, so a change shows up
/// by itself; this only reports how it went.
class ManagerActionsCubit extends Cubit<ManagerActionsState> {
  ManagerActionsCubit({
    required this._setSuspended,
    required this._assign,
    required this._takeDown,
  }) : super(const ManagerActionsState());

  final SetSuspended _setSuspended;
  final AssignInspection _assign;
  final TakeDownListing _takeDown;

  Future<void> suspend(AppUser user, {String? reason}) => _run(
    user.uid,
    () => _setSuspended(user: user, suspended: true, reason: reason),
    user.role == UserRole.inspector
        ? '${user.name} is deactivated. Their open cars are back in the queue.'
        : '${user.name} is suspended.',
  );

  Future<void> restore(AppUser user) => _run(
    user.uid,
    () => _setSuspended(user: user, suspended: false),
    '${user.name} can use BidCar again.',
  );

  Future<void> assign(String requestId, AppUser? inspector) => _run(
    requestId,
    () => _assign(requestId: requestId, inspector: inspector),
    inspector == null
        ? 'Back in the queue for any inspector.'
        : 'Assigned to ${inspector.name}.',
  );

  Future<void> takeDown(String listingId, String title, String reason) => _run(
    listingId,
    () => _takeDown(listingId: listingId, reason: reason),
    '$title is off BidCar. The seller has been told why.',
  );

  void acknowledge() => emit(ManagerActionsState(busyId: state.busyId));

  Future<void> _run(
    String id,
    Future<Either<Failure, Unit>> Function() action,
    String done,
  ) async {
    if (state.busyId != null) return;
    emit(ManagerActionsState(busyId: id));
    final result = await action();
    if (isClosed) return;
    emit(
      ManagerActionsState(message: result.fold((f) => f.message, (_) => done)),
    );
  }
}

class CreateInspectorState extends Equatable {
  const CreateInspectorState({this.saving = false, this.created, this.error});

  final bool saving;

  /// Set once the account exists: the login to hand over.
  final NewInspector? created;
  final String? error;

  @override
  List<Object?> get props => [saving, created, error];
}

/// One per "Add inspector" sheet, so the password is gone from memory's
/// reach as soon as the sheet closes.
class CreateInspectorCubit extends Cubit<CreateInspectorState> {
  CreateInspectorCubit({required this._createInspector})
    : super(const CreateInspectorState());

  final CreateInspector _createInspector;

  Future<void> create({
    required String managerId,
    required String name,
    required String email,
  }) async {
    if (state.saving || state.created != null) return;
    emit(const CreateInspectorState(saving: true));
    final result = await _createInspector(
      managerId: managerId,
      name: name,
      email: email,
    );
    if (isClosed) return;
    emit(
      result.fold(
        (f) => CreateInspectorState(error: f.message),
        (login) => CreateInspectorState(created: login),
      ),
    );
  }
}
