import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/locker.dart';
import '../../domain/failures/locker_failure.dart';
import '../../domain/usecases/add_lockers.dart';
import '../../domain/usecases/book_locker.dart';
import '../../domain/usecases/release_locker.dart';
import '../../domain/usecases/watch_lockers.dart';
import 'lockers_state.dart';

class LockersCubit extends Cubit<LockersState> {
  LockersCubit({
    required WatchLockers watchLockers,
    required AddLockers addLockers,
    required BookLocker bookLocker,
    required ReleaseLocker releaseLocker,
  })  : _watchLockers = watchLockers,
        _addLockers = addLockers,
        _bookLocker = bookLocker,
        _releaseLocker = releaseLocker,
        super(const LockersLoading());

  final WatchLockers _watchLockers;
  final AddLockers _addLockers;
  final BookLocker _bookLocker;
  final ReleaseLocker _releaseLocker;

  StreamSubscription<List<Locker>>? _subscription;
  List<Locker> _lockers = const [];

  void start() {
    emit(const LockersLoading());
    _subscription?.cancel();
    _subscription = _watchLockers().listen(
      (lockers) {
        _lockers = lockers;
        emit(lockers.isEmpty ? const LockersEmpty() : LockersLoaded(lockers));
      },
      onError: (Object error) {
        emit(LockersError(
          error is LockerFailure ? error.message : 'Could not load lockers.',
        ));
      },
    );
  }

  Future<String?> addLockers() => _run(_addLockers.call);

  Future<String?> book(Locker locker, String userId) => _run(
        () => _bookLocker(
          locker: locker,
          allLockers: _lockers,
          userId: userId,
        ),
      );

  Future<String?> release(Locker locker, String userId) =>
      _run(() => _releaseLocker(locker: locker, userId: userId));

  Future<String?> _run(Future<void> Function() action) async {
    try {
      await action();
      return null;
    } on LockerFailure catch (e) {
      return e.message;
    } catch (_) {
      return 'Something went wrong. Please try again.';
    }
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
