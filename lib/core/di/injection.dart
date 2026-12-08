import 'package:get_it/get_it.dart';
import 'package:http/http.dart' as http;

/// Service locator. Each layer gets its dependencies from here, so tests can
/// swap a real repository for a mock with one `sl.registerSingleton` call.
final sl = GetIt.instance;

/// Registers everything the app needs. Called once from `main` before
/// `runApp`. Order: external clients, then data sources, repositories, use
/// cases and finally Cubits/Blocs, feature by feature.
Future<void> configureDependencies() async {
  // External
  sl.registerLazySingleton<http.Client>(http.Client.new);

  // Features register here as they are built: auth, listings, inspection,
  // offers.
}

/// Clears every registration. Used by tests between runs.
Future<void> resetDependencies() => sl.reset();
