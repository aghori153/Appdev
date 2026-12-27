import 'package:flutter/material.dart';

import 'app/app.dart';
import 'core/di/injection.dart';
import 'core/firebase/firebase_setup.dart';
import 'features/auth/presentation/cubit/auth_cubit.dart';
import 'features/listings/presentation/cubit/favourites_cubit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await setUpFirebase();
  await configureDependencies();

  final authCubit = sl<AuthCubit>()..start();
  runApp(
    BidCarApp(authCubit: authCubit, favouritesCubit: sl<FavouritesCubit>()),
  );
}
