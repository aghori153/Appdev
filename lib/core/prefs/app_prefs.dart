import 'package:shared_preferences/shared_preferences.dart';

/// Small flags kept on this phone: whether the intro and each one-time tip
/// have been seen. Loaded once at startup, so screens read them without
/// waiting. Nothing here matters on another phone; anything that should
/// follow the member (favourites, offers) lives in Firestore.
class AppPrefs {
  AppPrefs(this._prefs);

  final SharedPreferences _prefs;

  static const _introKey = 'seen_intro';
  static String _tipKey(String id) => 'seen_tip_$id';

  bool get seenIntro => _prefs.getBool(_introKey) ?? false;

  Future<void> markIntroSeen() => _prefs.setBool(_introKey, true);

  bool seenTip(String id) => _prefs.getBool(_tipKey(id)) ?? false;

  Future<void> markTipSeen(String id) => _prefs.setBool(_tipKey(id), true);
}
