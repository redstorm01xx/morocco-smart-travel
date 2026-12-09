import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Persistance locale (mode démo sans Supabase provisionné).
///
/// En production, ces mêmes données vivent dans les tables Supabase
/// `profiles`, `favorites` et `reviews` (voir supabase/schema.sql) :
/// l'interface `AppState` est le seul point d'accès, ce qui rend le
/// branchement sur Supabase transparent pour les écrans.
class StorageService {
  final SharedPreferences _prefs;

  StorageService(this._prefs);

  static Future<StorageService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  static const _kEmail = 'demo_auth_email';
  static const _kPasswordHash = 'demo_auth_password_hash';
  static const _kConsent = 'demo_auth_consent';
  static const _kPreferences = 'user_preferences';
  static const _kOnboardingDone = 'onboarding_done';
  static const _kFavorites = 'favorite_place_ids';
  static const _kReviews = 'user_reviews';
  static const _kChatHistory = 'chat_history';
  static const _kSessionEmail = 'session_email';

  /// Hachage très simple (FNV-1a) — uniquement pour ne pas stocker le mot
  /// de passe en clair en mode démo local. Ne remplace pas Supabase Auth.
  static String demoHash(String value) {
    var hash = 0x811c9dc5;
    for (final unit in value.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash.toRadixString(16);
  }

  // --- Compte démo local -------------------------------------------------
  Future<void> saveDemoAccount(String email, String password, bool consent) async {
    await _prefs.setString(_kEmail, email.trim().toLowerCase());
    await _prefs.setString(_kPasswordHash, demoHash(password));
    await _prefs.setBool(_kConsent, consent);
  }

  String? get demoEmail => _prefs.getString(_kEmail);
  String? get demoPasswordHash => _prefs.getString(_kPasswordHash);

  // --- Session -----------------------------------------------------------
  Future<void> saveSessionEmail(String email) =>
      _prefs.setString(_kSessionEmail, email);
  String? get sessionEmail => _prefs.getString(_kSessionEmail);
  Future<void> clearSession() async {
    await _prefs.remove(_kSessionEmail);
  }

  // --- Préférences / onboarding -----------------------------------------
  Future<void> savePreferencesJson(String json) =>
      _prefs.setString(_kPreferences, json);
  String? get preferencesJson => _prefs.getString(_kPreferences);

  Future<void> setOnboardingDone(bool done) =>
      _prefs.setBool(_kOnboardingDone, done);
  bool get onboardingDone => _prefs.getBool(_kOnboardingDone) ?? false;

  // --- Favoris -----------------------------------------------------------
  Future<void> saveFavorites(Set<String> ids) =>
      _prefs.setStringList(_kFavorites, ids.toList());
  Set<String> get favorites =>
      (_prefs.getStringList(_kFavorites) ?? const []).toSet();

  // --- Avis publiés par l'utilisateur ------------------------------------
  Future<void> saveReviewsJson(List<Map<String, dynamic>> items) =>
      _prefs.setString(_kReviews, jsonEncode(items));
  List<Map<String, dynamic>> get userReviews {
    final raw = _prefs.getString(_kReviews);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];
    return decoded
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  // --- Historique de conversation ----------------------------------------
  Future<void> saveChatHistoryJson(List<Map<String, dynamic>> items) =>
      _prefs.setString(_kChatHistory, jsonEncode(items));
  List<Map<String, dynamic>> get chatHistory {
    final raw = _prefs.getString(_kChatHistory);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];
    return decoded
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<void> clearChatHistory() => _prefs.remove(_kChatHistory);
}
