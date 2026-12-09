/// Configuration externe de l'application (cahier des charges §5).
///
/// Aucune valeur n'est codée en dur : tout passe par des variables
/// `--dart-define`, par exemple :
///
///   flutter run \
///     --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
///     --dart-define=SUPABASE_PUBLISHABLE_KEY=eyJ... \
///     --dart-define=API_BASE_URL=http://10.0.2.2:8000
///
/// Sans SUPABASE_URL/SUPABASE_PUBLISHABLE_KEY, l'application fonctionne en
/// mode démo local (authentification et données persistées sur l'appareil)
/// afin de rester démontrable sans projet Supabase provisionné.
class AppConfig {
  static const String supabaseUrl =
      String.fromEnvironment('SUPABASE_URL');
  static const String _supabasePublishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  static const String _supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Clé publique Supabase (publishable key récente ou anon key).
  static const String supabaseKey =
      _supabasePublishableKey != '' ? _supabasePublishableKey : _supabaseAnonKey;

  /// Backend FastAPI (RAG). Sur émulateur Android, utiliser 10.0.2.2
  /// (l'hôte de développement vu depuis l'émulateur).
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );

  static const bool supabaseConfigured =
      supabaseUrl != '' && supabaseKey != '';
}
