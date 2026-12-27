import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get_it/get_it.dart';
import 'package:http/http.dart' as http;

import '../../features/auth/data/datasources/auth_remote_data_source.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/domain/usecases/session_usecases.dart';
import '../../features/auth/domain/usecases/sign_in.dart';
import '../../features/auth/domain/usecases/sign_up.dart';
import '../../features/auth/presentation/cubit/auth_cubit.dart';
import '../../features/listings/data/datasources/listings_remote_data_source.dart';
import '../../features/listings/data/repositories/listings_repository_impl.dart';
import '../../features/listings/domain/repositories/listings_repository.dart';
import '../../features/listings/domain/usecases/listing_usecases.dart';
import '../../features/listings/presentation/bloc/listings_bloc.dart';
import '../../features/listings/presentation/cubit/favourites_cubit.dart';
import '../../features/listings/presentation/cubit/listing_detail_cubit.dart';

/// Service locator. Each layer gets its dependencies from here, so tests can
/// swap a real repository for a mock with one `sl.registerSingleton` call.
final sl = GetIt.instance;

/// Registers everything the app needs. Called once from `main`, after
/// Firebase is initialised. Order: external clients, then data sources,
/// repositories, use cases and finally Cubits/Blocs, feature by feature.
Future<void> configureDependencies() async {
  // External
  sl
    ..registerLazySingleton<http.Client>(http.Client.new)
    ..registerLazySingleton<FirebaseAuth>(() => FirebaseAuth.instance)
    ..registerLazySingleton<FirebaseFirestore>(
      () => FirebaseFirestore.instance,
    );

  _registerAuth();
  _registerListings();
}

void _registerAuth() {
  sl
    ..registerLazySingleton(
      () => AuthRemoteDataSource(auth: sl(), firestore: sl()),
    )
    ..registerLazySingleton<AuthRepository>(() => AuthRepositoryImpl(sl()))
    ..registerLazySingleton(() => SignIn(sl()))
    ..registerLazySingleton(() => SignUp(sl()))
    ..registerLazySingleton(() => SignOut(sl()))
    ..registerLazySingleton(() => GetCurrentUser(sl()))
    ..registerLazySingleton(() => WatchAuthState(sl()))
    // One session for the whole app, so a singleton.
    ..registerLazySingleton(
      () => AuthCubit(
        watchAuthState: sl(),
        signIn: sl(),
        signUp: sl(),
        signOut: sl(),
      ),
    );
}

void _registerListings() {
  sl
    ..registerLazySingleton(() => ListingsRemoteDataSource(firestore: sl()))
    ..registerLazySingleton<ListingsRepository>(
      () => ListingsRepositoryImpl(sl()),
    )
    ..registerLazySingleton(() => WatchLiveListings(sl()))
    ..registerLazySingleton(() => WatchListing(sl()))
    ..registerLazySingleton(() => WatchFavouriteIds(sl()))
    ..registerLazySingleton(() => ToggleFavourite(sl()))
    // A new Bloc/Cubit per screen (factory): each search or detail screen
    // gets its own state and closes it when the screen goes away.
    ..registerFactory(() => ListingsBloc(watchLiveListings: sl()))
    ..registerFactory(() => ListingDetailCubit(watchListing: sl()))
    // Favourites are app-wide: one cubit, started when a member logs in.
    ..registerLazySingleton(
      () => FavouritesCubit(watchFavouriteIds: sl(), toggleFavourite: sl()),
    );
}

/// Clears every registration. Used by tests between runs.
Future<void> resetDependencies() => sl.reset();
