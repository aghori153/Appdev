import 'dart:async';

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

  /// The signed-in user with their profile, followed live: when a manager
  /// suspends the account, the app hears it straight away, not at the next
  /// login. During sign-up Firebase reports the new account before the
  /// profile is written; that moment comes through as null.
  ///
  /// Each login or logout drops the old profile subscription and starts a
  /// new one, so a late update from the last account can't come through.
  Stream<AppUserModel?> watchUser() {
    StreamSubscription<User?>? logins;
    StreamSubscription<void>? profile;
    late final StreamController<AppUserModel?> out;
    out = StreamController(
      onListen: () {
        logins = _auth.authStateChanges().listen((user) {
          unawaited(profile?.cancel());
          profile = null;
          if (user == null) {
            out.add(null);
            return;
          }
          profile = _users
              .doc(user.uid)
              .snapshots(includeMetadataChanges: true)
              // Firestore shows this phone's own writes before the server
              // has them. Acting on one early opens screens the rules still
              // refuse (the queue, just after a new inspector's password
              // change), so wait for the confirmed copy.
              .where((doc) => !doc.metadata.hasPendingWrites)
              .map((doc) {
                final data = doc.data();
                return data == null ? null : AppUserModel.fromMap(doc.id, data);
              })
              .distinct()
              .listen(out.add, onError: out.addError);
        }, onError: out.addError);
      },
      onCancel: () async {
        await profile?.cancel();
        await logins?.cancel();
      },
    );
    return out.stream;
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
      // Everyone signs up as a general user; a manager adds inspectors.
      role: UserRole.user,
    );
    await _users.doc(user.uid).set(profile.toCreateMap());
    return profile;
  }

  Future<void> signOut() => _auth.signOut();

  /// Replaces the generated password. Logging in again with the old one
  /// first proves it's really them, and Firebase refuses a password change
  /// without a recent login. The profile flag is cleared last, so it never
  /// says "changed" when it wasn't.
  Future<void> changePassword({
    required String current,
    required String next,
  }) async {
    final user = _auth.currentUser!;
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: user.email!, password: current),
    );
    await user.updatePassword(next);
    await _users.doc(user.uid).update({'mustChangePassword': false});
  }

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
