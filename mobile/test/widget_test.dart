import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:morocco_smart_travel/core/app_theme.dart';
import 'package:morocco_smart_travel/models/place.dart';
import 'package:morocco_smart_travel/screens/auth/login_screen.dart';
import 'package:morocco_smart_travel/services/auth_service.dart';
import 'package:morocco_smart_travel/services/storage_service.dart';
import 'package:morocco_smart_travel/state/app_state.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Écran Connexion : champs et bouton de la maquette',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.create();
    final state = AppState(
      storage: storage,
      authService: LocalAuthService(storage),
    );
    await state.init(placesOverride: const <Place>[]);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const LoginScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Connexion'), findsWidgets);
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.widgetWithText(FilledButton, 'Se connecter'), findsOneWidget);
    expect(find.text('Créer un compte'), findsOneWidget);
  });

  testWidgets('Bascule Connexion -> Inscription (mode intégré)',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.create();
    final state = AppState(
      storage: storage,
      authService: LocalAuthService(storage),
    );
    await state.init(placesOverride: const <Place>[]);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const LoginScreen(),
        ),
      ),
    );
    await tester.pump();

    await tester.ensureVisible(find.text('Créer un compte'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Créer un compte'));
    await tester.pump();

    expect(find.text('Inscription'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Créer le compte'),
        findsOneWidget);
    // Confirmation du mot de passe : 3 champs au total (e-mail + 2 mots de passe)
    expect(find.byType(TextFormField), findsNWidgets(3));
  });
}
