class LockerFailure implements Exception {
  const LockerFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

class LockerTaken extends LockerFailure {
  const LockerTaken() : super('This locker is already taken.');
}

class AlreadyHolding extends LockerFailure {
  const AlreadyHolding() : super('You are already holding a locker.');
}

class NotYours extends LockerFailure {
  const NotYours() : super('This locker is not yours.');
}
