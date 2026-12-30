import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'core/app_config.dart';
import 'core/app_localizations.dart';
import 'core/app_scroll_behavior.dart';
import 'core/app_theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/home_shell.dart';
import 'screens/preferences_screen.dart';
import 'services/api_client.dart';
import 'services/auth_service.dart';
import 'services/storage_service.dart';
import 'services/supabase_user_data_service.dart';
import 'state/app_state.dart';
import 'widgets/app_brand.dart';

/// Point d'entrée : l'application est toujours connectée à Supabase (URL et
/// clé publique fournies via `--dart-define`, jamais embarquées dans le dépôt).
/// Sans configuration ou en cas de coupure réseau, un écran explicite propose
/// de réessayer — jamais de bascule en mode démo local.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _SupabaseBootstrap());
}

class _SupabaseBootstrap extends StatefulWidget {
  const _SupabaseBootstrap();

  @override
  State<_SupabaseBootstrap> createState() => _SupabaseBootstrapState();
}

class _SupabaseBootstrapState extends State<_SupabaseBootstrap>
    with WidgetsBindingObserver {
  StorageService? _storage;
  AppState? _appState;
  StreamSubscription<sb.AuthState>? _authSubscription;
  bool _supabaseInitialized = false;
  bool _connecting = true;
  bool _missingConfig = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_connect());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_authSubscription?.cancel());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _appState != null) {
      // Supabase renouvelle le jeton via son propre observateur ; on recharge
      // aussi les données distantes pour rester à jour après une coupure.
      unawaited(_appState!.resync());
    }
  }

  Future<void> _connect() async {
    if (!mounted) return;
    setState(() {
      _connecting = true;
      _missingConfig = !AppConfig.supabaseConfigured;
    });
    if (_missingConfig) {
      debugPrint('Configuration Supabase absente : --dart-define requis.');
      setState(() => _connecting = false);
      return;
    }
    try {
      _storage ??= await StorageService.create();
      await _initializeSupabase();
      await _refreshPersistedSession();

      final app = AppState(
        storage: _storage!,
        authService: SupabaseAuthService(),
        apiClient: ApiClient(),
        supabaseUserData: SupabaseUserDataService(),
      );
      await app.init();

      await _authSubscription?.cancel();
      _authSubscription = sb.Supabase.instance.client.auth.onAuthStateChange
          .listen((data) {
        if (!mounted) return;
        unawaited(app.syncAuthState(event: data.event));
      });

      if (!mounted) return;
      setState(() {
        _appState = app;
        _connecting = false;
      });
    } catch (e) {
      debugPrint('Connexion Supabase impossible : $e');
      if (!mounted) return;
      setState(() {
        _connecting = false;
      });
    }
  }

  /// Initialise Supabase avec une session persistée et un renouvellement
  /// automatique du jeton, en réessayant en cas de coupure réseau passagère.
  Future<void> _initializeSupabase() async {
    if (_supabaseInitialized) return;
    Object? lastError;
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        await sb.Supabase.initialize(
          url: AppConfig.supabaseUrl,
          publishableKey: AppConfig.supabaseKey,
          authOptions: const sb.FlutterAuthClientOptions(
            persistSession: true,
            autoRefreshToken: true,
            detectSessionInUri: false,
          ),
        );
        _supabaseInitialized = true;
        return;
      } catch (e) {
        lastError = e;
        if (attempt < 2) {
          await Future<void>.delayed(
            Duration(milliseconds: 600 * (attempt + 1)),
          );
        }
      }
    }
    throw lastError ?? StateError('Impossible d\'initialiser Supabase.');
  }

  /// `supabase_flutter` restaure la session en tâche de fond : on force ici
  /// le renouvellement d'un jeton expiré avant de lire l'état de l'application
  /// afin que la session soit réellement valide dès le premier écran.
  Future<void> _refreshPersistedSession() async {
    final auth = sb.Supabase.instance.client.auth;
    final session = auth.currentSession;
    if (session == null || !session.isExpired) return;
    try {
      await auth.refreshSession();
    } catch (_) {
      // Un échec de renouvellement émet `signedOut` : l'utilisateur se
      // reconnecte alors explicitement à Supabase.
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = _appState;
    if (app != null) {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<AppState>.value(value: app),
        ],
        child: const MoroccoSmartTravelApp(),
      );
    }

    return MaterialApp(
      title: 'Morocco Smart Travel',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: _SupabaseConnectionScreen(
        connecting: _connecting,
        missingConfig: _missingConfig,
        onRetry: _connect,
      ),
    );
  }
}

/// Écran de connexion / reconnexion à Supabase (aucun repli démo).
class _SupabaseConnectionScreen extends StatelessWidget {
  final bool connecting;
  final bool missingConfig;
  final Future<void> Function() onRetry;

  const _SupabaseConnectionScreen({
    required this.connecting,
    required this.missingConfig,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BrandMark(size: 88),
                const SizedBox(height: 28),
                if (connecting) ...[
                  const SizedBox(
                    height: 24,
                    width: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    context.tr('supabase_connecting'),
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ] else ...[
                  Text(
                    context.tr(
                      missingConfig
                          ? 'supabase_missing_config'
                          : 'supabase_connection_error',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (!missingConfig) ...[
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh),
                      label: Text(context.tr('retry')),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class MoroccoSmartTravelApp extends StatelessWidget {
  const MoroccoSmartTravelApp({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return MaterialApp(
      title: 'Morocco Smart Travel',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      locale: Locale(state.preferences.language),
      supportedLocales: const [Locale('fr'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      scrollBehavior: const AppScrollBehavior(),
      home: const _AuthGate(),
    );
  }
}

/// Parcourt le tunnel de la maquette :
/// Connexion/Inscription → Préférences initiales → Accueil.
class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    if (!state.initialized) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BrandMark(size: 88),
                const SizedBox(height: 26),
                const SizedBox(
                  height: 24,
                  width: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.4),
                ),
                const SizedBox(height: 16),
                Text(
                  context.tr('loading'),
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (!state.isLoggedIn) {
      return const LoginScreen();
    }
    if (!state.onboardingDone) {
      return const PreferencesScreen(isOnboarding: true);
    }
    return const HomeShell();
  }
}
