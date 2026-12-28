/// The current time, as a service. Code that asks this instead of calling
/// `DateTime.now()` directly can be tested at any moment: tests register a
/// fixed clock ("47 hours after bidding closed") and the code believes it.
class Clock {
  const Clock([this._now = DateTime.now]);

  /// Always returns [time]. For tests.
  Clock.fixed(DateTime time) : this(() => time);

  final DateTime Function() _now;

  DateTime now() => _now();
}
