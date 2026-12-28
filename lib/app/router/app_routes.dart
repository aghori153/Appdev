/// Route paths, so screens never hard-code a string.
abstract final class AppRoutes {
  static const splash = '/splash';
  static const login = '/login';
  static const signUp = '/signup';

  /// Home: search and selling for members, the queue for inspectors.
  static const home = '/';

  /// Search results. Takes the search text as `?q=`.
  static const listings = '/listings';

  /// One car, e.g. `/listings/demo-civic-2019`.
  static String listing(String id) => '$listings/$id';

  /// The seller's list of offers on their car.
  static String listingOffers(String id) => '${listing(id)}/offers';

  /// The member's own cars ("Post a listing").
  static const sell = '/sell';

  /// The form asking for an inspection.
  static const requestInspection = '$sell/request';

  /// The inspector's guided inspection of one request.
  static String inspect(String requestId) => '/inspect/$requestId';

  /// The 360° viewer with the bundled demo car.
  static const spinPreview = '/spin-preview';

  /// Routes a signed-out user may see.
  static const public = {login, signUp};
}
