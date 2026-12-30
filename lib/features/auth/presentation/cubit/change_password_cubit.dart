import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/usecases/change_password.dart';

class ChangePasswordState extends Equatable {
  const ChangePasswordState({this.saving = false, this.error});

  final bool saving;
  final String? error;

  @override
  List<Object?> get props => [saving, error];
}

/// Saves the inspector's own password. There's no "done" state: the live
/// profile clears `mustChangePassword`, and the router moves on by itself.
class ChangePasswordCubit extends Cubit<ChangePasswordState> {
  ChangePasswordCubit({required this._changePassword})
    : super(const ChangePasswordState());

  final ChangePassword _changePassword;

  Future<void> save({required String current, required String next}) async {
    if (state.saving) return;
    emit(const ChangePasswordState(saving: true));
    final result = await _changePassword(current: current, next: next);
    if (isClosed) return;
    emit(ChangePasswordState(error: result.getLeft().toNullable()?.message));
  }
}
