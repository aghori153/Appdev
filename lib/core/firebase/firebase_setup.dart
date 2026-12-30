import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';

/// Run with `--dart-define=USE_EMULATOR=true` to use the Firebase Local
/// Emulator Suite instead of the live project (integration tests, demos).
const useFirebaseEmulator = bool.fromEnvironment('USE_EMULATOR');

/// Where the Firebase emulators are. The Android emulator reaches the PC's
/// localhost through 10.0.2.2.
String get emulatorHost =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android
    ? '10.0.2.2'
    : 'localhost';

/// Connects to Firebase. Must finish before any Firebase call.
Future<void> setUpFirebase() async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  if (useFirebaseEmulator) {
    await FirebaseAuth.instance.useAuthEmulator(emulatorHost, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(emulatorHost, 8080);
  }
}
