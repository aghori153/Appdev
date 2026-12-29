import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'features/auth/data/repositories/firebase_auth_repository.dart';
import 'features/lockers/data/repositories/firestore_locker_repository.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(
    LockerApp(
      authRepository: FirebaseAuthRepository(),
      lockerRepository: FirestoreLockerRepository(),
    ),
  );
}
