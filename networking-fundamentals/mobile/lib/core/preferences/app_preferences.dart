import 'package:shared_preferences/shared_preferences.dart';

/// Small, failure-tolerant wrapper around the platform preference store.
///
/// Preferences are a convenience, not a source of truth: if the platform
/// plugin is unavailable (for example in a pure widget test), reads fall back
/// to the documented defaults and writes become no-ops instead of crashing.
class AppPreferences {
  AppPreferences._();

  static const String _darkModeKey = 'app.darkMode';
  static const String _languageKey = 'app.languageCode';

  static final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  /// Returns the stored theme choice, or `true` (dark) by default.
  static Future<bool> loadDarkMode() async {
    try {
      return await _preferences.getBool(_darkModeKey) ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Returns the stored language code, or `en` by default.
  static Future<String> loadLanguageCode() async {
    try {
      final value = await _preferences.getString(_languageKey);
      return value == 'ar' ? 'ar' : 'en';
    } catch (_) {
      return 'en';
    }
  }

  static Future<void> saveDarkMode(bool value) async {
    try {
      await _preferences.setBool(_darkModeKey, value);
    } catch (_) {
      // A read-only or unavailable preference store must not break the UI.
    }
  }

  static Future<void> saveLanguageCode(String value) async {
    try {
      await _preferences.setString(_languageKey, value == 'ar' ? 'ar' : 'en');
    } catch (_) {
      // A read-only or unavailable preference store must not break the UI.
    }
  }
}
