/// What a user can do in BidCar. Stored as its [name] in the user's
/// Firestore document and checked by the security rules.
enum UserRole {
  /// Everyone who signs up: searches and makes offers, and can also post
  /// their own car for sale. One account for both sides of the market.
  user('Member', 'Buy and sell inspected cars'),

  /// BidCar staff: inspects cars and publishes listings. Never chosen at
  /// sign-up; a manager creates these accounts.
  inspector('Inspector', 'Inspect cars and publish listings'),

  /// BidCar staff: supervises inspectors, members and listings, and doesn't
  /// trade. Created only in the Firebase console, never by the app.
  manager('Manager', 'Supervise inspectors, members and listings');

  const UserRole(this.label, this.description);

  final String label;
  final String description;

  /// Parses a stored value. Anything other than a staff role is a general
  /// user, including accounts made when BidCar still had separate buyer and
  /// seller roles, and unknown values (fewest permissions).
  static UserRole fromName(String? value) =>
      values.firstWhere((r) => r.name == value, orElse: () => user);
}
