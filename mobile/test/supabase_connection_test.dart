import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morocco_smart_travel/core/app_config.dart';
import 'package:morocco_smart_travel/core/app_theme.dart';
import 'package:morocco_smart_travel/screens/auth/widgets/auth_widgets.dart';
import 'package:morocco_smart_travel/services/auth_service.dart';
import 'package:morocco_smart_travel/services/storage_service.dart';
import 'package:morocco_smart_travel/state/app_state.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

class _SupabaseAuthStub implements AuthService {
  @override
  String? currentEmail;
  @override
  bool isDemo = false;

  _SupabaseAuthStub(this.currentEmail);

  @override
  String? get accessToken => null;
  @override
  bool get isAdmin => false;

  @override
  Future<AuthResult> signIn({required String email, required String password}) async =>
      AuthResult(email: email);

  @override
  Future<AuthResult> signUp({
    required String email,
    required String password,
    required bool consent,
  }) async => AuthResult(email: email);

  @override
  Future<void> signOut() async {}

  @override
  Future<bool> refreshSession() async => false;
}

void main() {
  test('aucune clé secrète ni URL de projet live n\'est embarquée', () {
    expect(AppConfig.supabaseKey, isNot(startsWith('sb_secret_')));
    expect(AppConfig.supabaseKey, isNot(startsWith('sbp_')));
    expect(AppConfig.supabaseUrl, isNot(contains('brtgnttqvbyjcuvjkqmo')));
    expect(AppConfig.supabaseConfigured,
        AppConfig.supabaseUrl != '' && AppConfig.isPublicSupabaseKey);
    if (AppConfig.supabaseUrl == '') {
      expect(AppConfig.supabaseSessionKey, '');
    } else {
      expect(
        AppConfig.supabaseSessionKey,
        'sb-${Uri.parse(AppConfig.supabaseUrl).host.split('.').first}-auth-token',
      );
    }
  });

  test('mode Supabase : ne restaure pas un e-mail local sans session valide',
      () async {
    SharedPreferences.setMockInitialValues({'session_email': 'ancien@test.fr'});
    final storage = await StorageService.create();
    final state = AppState(
      storage: storage,
      authService: _SupabaseAuthStub(null),
    );
    await state.init(placesOverride: const []);
    expect(state.isDemoMode, isFalse);
    expect(state.isLoggedIn, isFalse);
  });

  test('mode Supabase : restaure la session depuis Supabase', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.create();
    final state = AppState(
      storage: storage,
      authService: _SupabaseAuthStub('admin@example.test'),
    );
    await state.init(placesOverride: const []);
    expect(state.isLoggedIn, isTrue);
    expect(state.userEmail, 'admin@example.test');

    await state.syncAuthState(event: sb.AuthChangeEvent.signedOut);
    expect(state.isLoggedIn, isFalse);
  });

  testWidgets('les erreurs réseau Supabase sont expliquées clairement',
      (tester) async {
    late String message;
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: AppState(
          storage: await StorageService.create(),
          authService: _SupabaseAuthStub(null),
        ),
        child: MaterialApp(
          locale: const Locale('fr'),
          supportedLocales: const [Locale('fr'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: AppTheme.light,
          home: Builder(
            builder: (context) {
              message = authErrorMessage(context, 'network');
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    expect(message, contains('connexion internet'));
  });
}
