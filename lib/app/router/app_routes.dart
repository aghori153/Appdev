/// Route paths, so screens never hard-code a string.
abstract final class AppRoutes {
  static const splash = '/splash';

  /// The three-screen intro, shown once on a new phone.
  static const welcome = '/welcome';

  /// The same intro, opened again from the account menu.
  static const howItWorks = '/how-it-works';
  static const login = '/login';
  static const signUp = '/signup';

  /// A new inspector replacing the generated password.
  static const setPassword = '/set-password';

  /// What a suspended account sees instead of the app.
  static const suspended = '/suspended';

  /// Home: search and selling for members, the queue for inspectors, the
  /// office for managers.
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

  /// The buyer's wallet, bids and choices.
  static const myOffers = '/my-offers';

  /// Building a group of 2 or 3 cars. Takes the starting car as `?car=`.
  static const newGroup = '/my-offers/new-group';

  /// Notes about offers, wins and deposits.
  static const activity = '/activity';

  /// Routes a signed-out user may see.
  static const public = {login, signUp, welcome};
}
