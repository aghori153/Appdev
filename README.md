# App Name

CSE-450 Flutter project: Firebase, Clean Architecture, flutter_bloc.

## Connect Firebase

    flutter pub get
    flutterfire configure --project=final-85dad --platforms=android,web
    firebase deploy --only firestore:rules --project final-85dad

## Run and test

    flutter run
    flutter test --update-goldens
    flutter test

## Rename the main thing

    dart run tool/rename.dart Ride

Renames `Thing` to `Ride` in every class, file, import and rule.
