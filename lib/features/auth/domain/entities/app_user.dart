import 'package:equatable/equatable.dart';

import 'user_role.dart';

/// A signed-in BidCar user: their Firebase Auth identity plus the profile
/// stored in `users/{uid}`.
class AppUser extends Equatable {
  const AppUser({
    required this.uid,
    required this.email,
    required this.name,
    required this.role,
  });

  final String uid;
  final String email;
  final String name;
  final UserRole role;

  /// First letter of the name, for avatars.
  String get initial => name.isEmpty ? '?' : name.trim()[0].toUpperCase();

  @override
  List<Object?> get props => [uid, email, name, role];
}
