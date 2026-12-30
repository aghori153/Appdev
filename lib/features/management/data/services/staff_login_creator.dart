import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/firebase/firebase_setup.dart';

/// Creates a login for someone else without logging the manager out.
///
/// Firebase signs a phone in as any account it creates. So the account is
/// created on a second, temporary connection to the same project, which has
/// its own signed-in user. The manager's session, on the main connection,
/// never notices.
class StaffLoginCreator {
  const StaffLoginCreator();

  /// Creates the login, then runs [saveProfile] with its uid. If that fails
  /// the login is deleted again, so no account is left without a profile
  /// (and the same email can be tried again).
  Future<void> create({
    required String email,
    required String password,
    required Future<void> Function(String uid) saveProfile,
  }) async {
    final (auth, close) = await connect();
    try {
      final credential = await auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = credential.user!;
      try {
        await saveProfile(user.uid);
      } catch (_) {
        await user.delete();
        rethrow;
      }
      await auth.signOut();
    } finally {
      await close();
    }
  }

  /// The temporary connection, and how to close it. Tests replace this.
  @protected
  Future<(FirebaseAuth, Future<void> Function())> connect() async {
    final app = await Firebase.initializeApp(
      name: 'staff-${DateTime.now().microsecondsSinceEpoch}',
      options: Firebase.app().options,
    );
    final auth = FirebaseAuth.instanceFor(app: app);
    if (useFirebaseEmulator) {
      await auth.useAuthEmulator(emulatorHost, 9099);
    }
    return (auth, app.delete);
  }
}
