import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../domain/entities/user_role.dart';
import '../models/app_user_model.dart';

/// Thrown when Firebase Auth has the account but `users/{uid}` is missing.
class ProfileNotFoundException implements Exception {
  const ProfileNotFoundException();
}

/// Talks to Firebase Auth and the `users` collection. Throws Firebase
/// exceptions as-is; the repository turns them into Failures.
class AuthRemoteDataSource {
  /// Called as `AuthRemoteDataSource(auth: ..., firestore: ...)`.
  AuthRemoteDataSource({required this._auth, required this._firestore});

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');

  /// Every auth change, with the profile loaded. During sign-up Firebase
  /// reports the new account before the profile is written; that moment
  /// comes through as null, and [signUp]'s own result follows.
  Stream<AppUserModel?> watchUser() {
    return _auth.authStateChanges().asyncMap((user) async {
      if (user == null) return null;
      return _loadProfile(user.uid, required: false);
    });
  }

  Future<AppUserModel?> currentUser() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    return _loadProfile(user.uid, required: false);
  }

  Future<AppUserModel> signIn({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return (await _loadProfile(credential.user!.uid, required: true))!;
  }

  Future<AppUserModel> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = credential.user!;
    await user.updateDisplayName(name);

    final profile = AppUserModel(
      uid: user.uid,
      email: email,
      name: name,
      // Everyone signs up as a general user; inspectors are set by an admin.
      role: UserRole.user,
    );
    await _users.doc(user.uid).set(profile.toCreateMap());
    return profile;
  }

  Future<void> signOut() => _auth.signOut();

  Future<AppUserModel?> _loadProfile(
    String uid, {
    required bool required,
  }) async {
    final snapshot = await _users.doc(uid).get();
    final data = snapshot.data();
    if (data == null) {
      if (required) throw const ProfileNotFoundException();
      return null;
    }
    return AppUserModel.fromMap(uid, data);
  }
}
