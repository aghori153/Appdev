import 'package:equatable/equatable.dart';

import '../../domain/entities/locker.dart';

sealed class LockersState extends Equatable {
  const LockersState();

  @override
  List<Object?> get props => [];
}

class LockersLoading extends LockersState {
  const LockersLoading();
}

class LockersLoaded extends LockersState {
  const LockersLoaded(this.lockers);

  final List<Locker> lockers;

  @override
  List<Object?> get props => [lockers];
}

class LockersEmpty extends LockersState {
  const LockersEmpty();
}

class LockersError extends LockersState {
  const LockersError(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}
