import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final storage = await StorageService.create();

  AuthService authService;
  if (AppConfig.supabaseConfigured) {
    try {
      await Supabase.initialize(
        url: AppConfig.supabaseUrl,
        publishableKey: AppConfig.supabaseKey,
      );
      authService = SupabaseAuthService();
    } catch (_) {
      // Repli démo local si l'initialisation Supabase échoue.
      authService = LocalAuthService(storage);
    }
  } else {
    authService = LocalAuthService(storage);
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AppState(
            storage: storage,
            authService: authService,
            apiClient: ApiClient(),
            supabaseUserData: authService is SupabaseAuthService
                ? SupabaseUserDataService()
                : null,
          )..init(),
        ),
      ],
      child: const MoroccoSmartTravelApp(),
    ),
  );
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
