import 'dart:math';

/// Makes the temporary password for a new inspector.
///
/// Uses [Random.secure], the phone's cryptographic source: a plain [Random]
/// can be predicted from its seed. Characters that look alike (0/O, 1/l/I)
/// are left out, because someone may have to type this from a note.
class PasswordGenerator {
  PasswordGenerator([Random? random]) : _random = random ?? Random.secure();

  final Random _random;

  static const length = 12;
  static const upper = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
  static const lower = 'abcdefghijkmnpqrstuvwxyz';
  static const digits = '23456789';

  /// At least one of each kind, then anything, shuffled so the guaranteed
  /// ones aren't always first.
  String call() {
    const all = upper + lower + digits;
    final chars = [
      _pick(upper),
      _pick(lower),
      _pick(digits),
      for (var i = 3; i < length; i++) _pick(all),
    ]..shuffle(_random);
    return chars.join();
  }

  String _pick(String from) => from[_random.nextInt(from.length)];
}
