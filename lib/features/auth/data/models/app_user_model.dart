import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/app_user.dart';
import '../../domain/entities/user_role.dart';

/// [AppUser] plus conversion to and from the `users/{uid}` document.
class AppUserModel extends AppUser {
  const AppUserModel({
    required super.uid,
    required super.email,
    required super.name,
    required super.role,
    super.suspended,
    super.suspendedReason,
    super.mustChangePassword,
  });

  factory AppUserModel.fromMap(String uid, Map<String, dynamic> map) {
    return AppUserModel(
      uid: uid,
      email: map['email'] as String? ?? '',
      name: map['name'] as String? ?? '',
      role: UserRole.fromName(map['role'] as String?),
      suspended: map['suspended'] as bool? ?? false,
      suspendedReason: map['suspendedReason'] as String?,
      mustChangePassword: map['mustChangePassword'] as bool? ?? false,
    );
  }

  /// Fields written when the profile is created. `createdAt` uses the server
  /// clock, so it can't be faked from the device.
  Map<String, dynamic> toCreateMap() => {
    'email': email,
    'name': name,
    'role': role.name,
    'createdAt': FieldValue.serverTimestamp(),
  };

  /// Plain entity, so equality checks against [AppUser] work in tests.
  AppUser toEntity() => AppUser(
    uid: uid,
    email: email,
    name: name,
    role: role,
    suspended: suspended,
    suspendedReason: suspendedReason,
    mustChangePassword: mustChangePassword,
  );
}
