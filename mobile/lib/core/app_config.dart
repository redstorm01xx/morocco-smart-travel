import 'dart:convert';

/// Configuration externe de l'application (cahier des charges §5).
///
/// L'application est **toujours** connectée à Supabase : aucun mode démo local
/// avec comptes fictifs n'est proposé. L'URL et la clé publique du projet
/// (`sb_publishable_...` ou clé `anon` legacy) sont fournies à la compilation
/// via `--dart-define` et ne sont **jamais** stockées dans le dépôt :
///
///   flutter run \
///     --dart-define=SUPABASE_URL=`https://<ref>.supabase.co` \
///     --dart-define=SUPABASE_PUBLISHABLE_KEY=`sb_publishable_...` \
///     --dart-define=API_BASE_URL=http://10.0.2.2:8000
///
/// Seules les clés publiques protégées par RLS sont acceptées : une clé
/// `service_role` (`sb_secret_...` ou JWT `role=service_role`) ou un Personal
/// Access Token (`sbp_...`) est refusé par [supabaseConfigured] et ne doit
/// jamais être transmis à l'application Flutter.
///
/// Sur émulateur Android, le backend local est joignable à `http://10.0.2.2:8000`
/// (et sur un appareil physique à l'adresse LAN de la machine qui héberge le
/// backend), à passer via `API_BASE_URL`.
class AppConfig {
  /// URL du projet Supabase (obligatoire, fournie via --dart-define).
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  static const String _supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  static const String _supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  /// Clé publique Supabase (publishable key récente ou anon key legacy).
  static const String supabaseKey = _supabasePublishableKey != ''
      ? _supabasePublishableKey
      : _supabaseAnonKey;

  /// Backend FastAPI (RAG). Sur émulateur Android, utiliser 10.0.2.2
  /// (l'hôte de développement vu depuis l'émulateur).
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );

  /// Vrai uniquement pour une clé client publique (jamais un secret).
  static bool get isPublicSupabaseKey => _isPublicKey(supabaseKey);

  /// Vrai dès que l'URL et une clé publique Supabase sont fournies.
  static bool get supabaseConfigured =>
      supabaseUrl != '' && isPublicSupabaseKey;

  /// Identifiant unique du projet Supabase, utilisé pour la clé de session.
  static String get supabaseProjectRef =>
      supabaseUrl.isEmpty ? '' : Uri.parse(supabaseUrl).host.split('.').first;

  /// Nom de la clé de session persistée par supabase_flutter.
  static String get supabaseSessionKey =>
      supabaseProjectRef.isEmpty ? '' : 'sb-$supabaseProjectRef-auth-token';

  static bool _isPublicKey(String key) {
    if (key.startsWith('sb_publishable_')) return true;
    if (key.startsWith('sb_secret_') || key.startsWith('sbp_')) return false;
    if (!key.startsWith('eyJ')) return false;
    // Anciennes clés `anon` (JWT) : on décode le champ `role` pour refuser
    // tout jeton `service_role`.
    try {
      final parts = key.split('.');
      if (parts.length < 2) return false;
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      return payload is Map<String, dynamic> && payload['role'] == 'anon';
    } catch (_) {
      return false;
    }
  }
}
