import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get_it/get_it.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase/supabase.dart';

import '../../features/auth/data/datasources/auth_remote_data_source.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/domain/usecases/change_password.dart';
import '../../features/auth/domain/usecases/session_usecases.dart';
import '../../features/auth/domain/usecases/sign_in.dart';
import '../../features/auth/domain/usecases/sign_up.dart';
import '../../features/auth/presentation/cubit/auth_cubit.dart';
import '../../features/auth/presentation/cubit/change_password_cubit.dart';
import '../../features/bidding/data/datasources/bidding_remote_data_source.dart';
import '../../features/bidding/data/repositories/bidding_repository_impl.dart';
import '../../features/bidding/domain/repositories/bidding_repository.dart';
import '../../features/bidding/domain/usecases/bidding_usecases.dart';
import '../../features/bidding/presentation/cubit/bidding_cubits.dart';
import '../../features/bidding/presentation/cubit/group_builder_cubit.dart';
import '../../features/inspection/data/datasources/inspection_remote_data_source.dart';
import '../../features/inspection/data/repositories/inspection_repository_impl.dart';
import '../../features/inspection/data/services/file_capture_draft_store.dart';
import '../../features/inspection/data/services/native_image_compressor.dart';
import '../../features/inspection/data/services/supabase_photo_storage.dart';
import '../../features/inspection/domain/repositories/inspection_repository.dart';
import '../../features/inspection/domain/services/photo_services.dart';
import '../../features/inspection/domain/usecases/inspection_usecases.dart';
import '../../features/inspection/domain/usecases/publish_inspection.dart';
import '../../features/inspection/presentation/camera/camera_capture_service.dart';
import '../../features/inspection/presentation/camera/capture_service.dart';
import '../../features/inspection/presentation/cubit/inspection_capture_cubit.dart';
import '../../features/inspection/presentation/cubit/request_actions_cubits.dart';
import '../../features/listings/data/datasources/listings_remote_data_source.dart';
import '../../features/listings/data/repositories/listings_repository_impl.dart';
import '../../features/listings/domain/repositories/listings_repository.dart';
import '../../features/listings/domain/usecases/listing_usecases.dart';
import '../../features/listings/presentation/bloc/listings_bloc.dart';
import '../../features/listings/presentation/cubit/favourites_cubit.dart';
import '../../features/listings/presentation/cubit/listing_detail_cubit.dart';
import '../../features/listings/presentation/seller/seller_actions_cubit.dart';
import '../../features/management/data/datasources/management_remote_data_source.dart';
import '../../features/management/data/repositories/management_repository_impl.dart';
import '../../features/management/domain/password_generator.dart';
import '../../features/management/domain/repositories/management_repository.dart';
import '../../features/management/domain/usecases/management_usecases.dart';
import '../../features/management/presentation/cubit/management_cubits.dart';
import '../../features/offers/data/datasources/offers_remote_data_source.dart';
import '../../features/offers/data/repositories/offers_repository_impl.dart';
import '../../features/offers/domain/repositories/offers_repository.dart';
import '../../features/offers/domain/usecases/offer_usecases.dart';
import '../../features/offers/presentation/cubit/offers_cubits.dart';
import '../prefs/app_prefs.dart';
import '../supabase/supabase_config.dart';
import '../utils/clock.dart';

/// Service locator. Each layer gets its dependencies from here, so tests can
/// swap a real repository for a mock with one `sl.registerSingleton` call.
final sl = GetIt.instance;

/// The app's clock: the registered one (a fixed time in tests), or the
/// real time when nothing is registered.
Clock get appClock => sl.isRegistered<Clock>() ? sl<Clock>() : const Clock();

/// Registers everything the app needs. Called once from `main`, after
/// Firebase is initialised. Order: external clients, then data sources,
/// repositories, use cases and finally Cubits/Blocs, feature by feature.
Future<void> configureDependencies() async {
  // Flags on this phone (intro and tips seen), loaded once so screens can
  // read them without waiting.
  sl.registerSingleton(AppPrefs(await SharedPreferences.getInstance()));

  // External
  sl
    ..registerLazySingleton<Clock>(Clock.new)
    ..registerLazySingleton<http.Client>(http.Client.new)
    ..registerLazySingleton<FirebaseAuth>(() => FirebaseAuth.instance)
    ..registerLazySingleton<FirebaseFirestore>(() => FirebaseFirestore.instance)
    // Photo storage. Every request carries the signed-in member's Firebase
    // token; Supabase checks it against our storage rule. getIdToken()
    // refreshes the token by itself when it is about to expire.
    ..registerLazySingleton<SupabaseClient>(
      () => SupabaseClient(
        SupabaseConfig.url,
        SupabaseConfig.publishableKey,
        accessToken: () async => sl<FirebaseAuth>().currentUser?.getIdToken(),
      ),
    );

  _registerAuth();
  _registerListings();
  _registerInspection();
  _registerOffers();
  _registerBidding();
  _registerManagement();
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
    ..registerLazySingleton(() => ChangePassword(sl()))
    ..registerFactory(() => ChangePasswordCubit(changePassword: sl()))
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
    ..registerLazySingleton(
      () => ListingsRemoteDataSource(firestore: sl(), clock: sl()),
    )
    ..registerLazySingleton<ListingsRepository>(
      () => ListingsRepositoryImpl(sl()),
    )
    ..registerLazySingleton(() => WatchLiveListings(sl()))
    ..registerLazySingleton(() => WatchListing(sl()))
    ..registerLazySingleton(() => WatchFavouriteIds(sl()))
    ..registerLazySingleton(() => ToggleFavourite(sl()))
    ..registerLazySingleton(() => RenewBidding(sl()))
    // A new Bloc/Cubit per screen (factory): each search or detail screen
    // gets its own state and closes it when the screen goes away.
    ..registerFactory(() => ListingsBloc(watchLiveListings: sl(), clock: sl()))
    ..registerFactory(() => ListingDetailCubit(watchListing: sl()))
    // Favourites are app-wide: one cubit, started when a member logs in.
    ..registerLazySingleton(
      () => FavouritesCubit(watchFavouriteIds: sl(), toggleFavourite: sl()),
    );
}

void _registerInspection() {
  sl
    ..registerLazySingleton(
      () => InspectionRemoteDataSource(firestore: sl(), clock: sl()),
    )
    ..registerLazySingleton<InspectionRepository>(
      () => InspectionRepositoryImpl(sl()),
    )
    ..registerLazySingleton<PhotoStorage>(
      () => SupabasePhotoStorage(client: sl()),
    )
    ..registerLazySingleton<ImageCompressor>(NativeImageCompressor.new)
    ..registerLazySingleton<CaptureDraftStore>(FileCaptureDraftStore.new)
    ..registerLazySingleton(() => RequestInspection(sl()))
    ..registerLazySingleton(() => WatchMyRequests(sl()))
    ..registerLazySingleton(() => WatchInspectionQueue(sl()))
    ..registerLazySingleton(() => GetInspectionRequest(sl()))
    ..registerLazySingleton(() => ClaimInspection(sl()))
    ..registerLazySingleton(() => RequestReinspection(sl()))
    ..registerFactory(
      () => SellerActionsCubit(renewBidding: sl(), requestReinspection: sl()),
    )
    ..registerLazySingleton(
      () =>
          PublishInspection(storage: sl(), compressor: sl(), repository: sl()),
    )
    // A fresh camera for each screen that shows one.
    ..registerFactory<CaptureService>(CameraCaptureService.new)
    ..registerFactory(() => RequestInspectionCubit(requestInspection: sl()))
    ..registerFactory(() => ClaimCubit(claimInspection: sl()))
    ..registerFactory(
      () =>
          InspectionCaptureCubit(getRequest: sl(), drafts: sl(), publish: sl()),
    );
}

void _registerOffers() {
  sl
    ..registerLazySingleton(
      () => OffersRemoteDataSource(firestore: sl(), clock: sl()),
    )
    ..registerLazySingleton<OffersRepository>(() => OffersRepositoryImpl(sl()))
    ..registerLazySingleton(() => PlaceOffer(sl()))
    ..registerLazySingleton(() => WatchOffers(sl()))
    ..registerLazySingleton(() => AcceptOffer(sl()))
    ..registerFactory(() => OffersCubit(watchOffers: sl()))
    ..registerFactory(() => PlaceOfferCubit(placeOffer: sl()))
    ..registerFactory(() => AcceptOfferCubit(acceptOffer: sl()));
}

void _registerBidding() {
  sl
    ..registerLazySingleton(
      () => BiddingRemoteDataSource(firestore: sl(), offers: sl(), clock: sl()),
    )
    ..registerLazySingleton<BiddingRepository>(
      () => BiddingRepositoryImpl(sl()),
    )
    ..registerLazySingleton(() => WatchWallet(sl()))
    ..registerLazySingleton(() => TopUpWallet(sl()))
    ..registerLazySingleton(() => WatchBids(sl()))
    ..registerLazySingleton(() => CreateBid(sl()))
    ..registerLazySingleton(() => AddToGroup(sl()))
    ..registerLazySingleton(() => ChooseTake(sl()))
    ..registerLazySingleton(() => ChooseKeepWaiting(sl()))
    ..registerLazySingleton(() => SettleBid(sl()))
    ..registerLazySingleton(() => CompletePurchase(sl()))
    ..registerLazySingleton(() => BackOut(sl()))
    ..registerLazySingleton(() => WatchActivity(sl()))
    ..registerLazySingleton(() => MarkActivityRead(sl()))
    ..registerLazySingleton(() => MarkAllActivityRead(sl()))
    ..registerFactory(
      () => MyBidsCubit(
        watchWallet: sl(),
        watchBids: sl(),
        topUpWallet: sl(),
        createBid: sl(),
        addToGroup: sl(),
        chooseTake: sl(),
        chooseKeepWaiting: sl(),
        settleBid: sl(),
        completePurchase: sl(),
        backOut: sl(),
      ),
    )
    ..registerFactory(
      () =>
          ActivityCubit(watchActivity: sl(), markRead: sl(), markAllRead: sl()),
    )
    ..registerFactory(
      () => GroupBuilderCubit(watchLiveListings: sl(), clock: sl()),
    );
}

void _registerManagement() {
  sl
    ..registerLazySingleton(() => ManagementRemoteDataSource(firestore: sl()))
    ..registerLazySingleton<ManagementRepository>(
      () => ManagementRepositoryImpl(sl()),
    )
    ..registerLazySingleton(PasswordGenerator.new)
    ..registerLazySingleton(() => WatchPeople(sl()))
    ..registerLazySingleton(() => CreateInspector(sl(), sl()))
    ..registerLazySingleton(() => SetSuspended(sl()))
    ..registerLazySingleton(() => AssignInspection(sl()))
    ..registerLazySingleton(() => TakeDownListing(sl()))
    ..registerFactory(
      () =>
          ManagerActionsCubit(setSuspended: sl(), assign: sl(), takeDown: sl()),
    )
    ..registerFactory(() => CreateInspectorCubit(createInspector: sl()));
}

/// Clears every registration. Used by tests between runs.
Future<void> resetDependencies() => sl.reset();
