/// What a user can do in BidCar. Stored as its [name] in the user's
/// Firestore document and checked by the security rules.
enum UserRole {
  /// Everyone who signs up: searches and makes offers, and can also post
  /// their own car for sale. One account for both sides of the market.
  user('Member', 'Buy and sell inspected cars'),

  /// BidCar staff: inspects cars and publishes listings. Never chosen at
  /// sign-up; set by an admin in the Firebase console.
  inspector('Inspector', 'Inspect cars and publish listings');

  const UserRole(this.label, this.description);

  final String label;
  final String description;

  /// Parses a stored value. Anything other than `inspector` is a general
  /// user, including accounts made when BidCar still had separate buyer and
  /// seller roles, and unknown values (fewest permissions).
  static UserRole fromName(String? value) =>
      value == inspector.name ? inspector : user;
}
