import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/app_config.dart';
import 'core/app_theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/home_shell.dart';
import 'screens/preferences_screen.dart';
import 'services/api_client.dart';
import 'services/auth_service.dart';
import 'services/storage_service.dart';
import 'state/app_state.dart';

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
    return MaterialApp(
      title: 'Morocco Smart Travel',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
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
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 28,
                width: 28,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppTheme.accent,
                ),
              ),
              SizedBox(height: 16),
              Text(
                'Morocco Smart Travel',
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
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
