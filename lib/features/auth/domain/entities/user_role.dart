/// What a user does in BidCar. Stored as its [name] in the user's Firestore
/// document and checked by the security rules.
enum UserRole {
  /// Browses inspected cars and places offers.
  buyer('Buyer', 'Browse inspected cars and make offers'),

  /// Requests inspections and accepts offers on their cars.
  seller('Seller', 'Get your car inspected and receive offers'),

  /// BidCar staff: inspects cars and publishes listings. Cannot be chosen at
  /// sign-up; set by an admin in the Firebase console.
  inspector('Inspector', 'Inspect cars and publish listings');

  const UserRole(this.label, this.description);

  final String label;
  final String description;

  /// Roles a person can pick when creating an account.
  static const selfService = [buyer, seller];

  /// Parses a stored value. Unknown values fall back to [buyer], the role
  /// with the fewest permissions.
  static UserRole fromName(String? value) {
    return UserRole.values.firstWhere(
      (role) => role.name == value,
      orElse: () => UserRole.buyer,
    );
  }
}
