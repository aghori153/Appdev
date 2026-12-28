/// Supabase project used for photo storage.
///
/// The publishable key is meant to ship inside the app: on its own it can
/// only do what the storage rules allow, and our rule only lets in uploads
/// carrying a Firebase login token from the BidCar project. Never put the
/// secret (service_role) key in the app.
abstract final class SupabaseConfig {
  static const url = 'https://ebsuezwwusdqscechtxp.supabase.co';
  static const publishableKey =
      'sb_publishable_v5u7SG67bu97Hnw5JAdRGg_zrsyntnb';

  /// Public bucket holding every listing photo, as `cars/<listingId>/...`.
  static const bucket = 'listings';
}
