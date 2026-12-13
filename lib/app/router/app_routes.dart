/// Route paths, so screens never hard-code a string.
abstract final class AppRoutes {
  static const splash = '/splash';
  static const login = '/login';
  static const signUp = '/signup';

  /// Home: the listings, requests or inspection queue, depending on role.
  static const home = '/';

  /// Routes a signed-out user may see.
  static const public = {login, signUp};
}
