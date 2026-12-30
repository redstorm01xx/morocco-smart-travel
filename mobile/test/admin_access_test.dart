import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:morocco_smart_travel/core/app_theme.dart';
import 'package:morocco_smart_travel/screens/admin/admin_screen.dart';
import 'package:morocco_smart_travel/screens/tabs/profile_tab.dart';
import 'package:morocco_smart_travel/services/admin_service.dart';
import 'package:morocco_smart_travel/services/auth_service.dart';
import 'package:morocco_smart_travel/services/storage_service.dart';
import 'package:morocco_smart_travel/state/app_state.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object body, [int status = 200]) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

class _FakeAuthService implements AuthService {
  @override
  final String? currentEmail;
  @override
  final bool isAdmin;
  @override
  final bool isDemo;
  @override
  final String? accessToken;
  bool signedOut = false;

  _FakeAuthService({
    this.currentEmail = 'compte@example.test',
    this.isAdmin = false,
    this.isDemo = false,
    this.accessToken = 'jeton-session',
  });

  @override
  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async => AuthResult(email: currentEmail ?? email, isDemo: isDemo);

  @override
  Future<AuthResult> signUp({
    required String email,
    required String password,
    required bool consent,
  }) async => AuthResult(email: currentEmail ?? email, isDemo: isDemo);

  @override
  Future<void> signOut() async {
    signedOut = true;
  }

  @override
  Future<bool> refreshSession() async => false;
}

Future<AppState> _stateWith(AuthService auth, {AdminService? admin}) async {
  SharedPreferences.setMockInitialValues({});
  final storage = await StorageService.create();
  return AppState(storage: storage, authService: auth, adminService: admin);
}

Widget _app(AppState state, Widget home) {
  return ChangeNotifierProvider<AppState>.value(
    value: state,
    child: MaterialApp(
      theme: AppTheme.light,
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

Map<String, dynamic> _adminData(String path) {
  if (path == '/admin/places') {
    return {
      'id': 'jardin-majorelle',
      'name_fr': 'Jardin Majorelle',
      'name_en': 'Majorelle Garden',
      'city': 'Marrakech',
      'category': 'nature',
      'description_fr': 'Jardin bleu et jaune.',
      'description_en': 'Blue and yellow garden.',
      'hours_fr': '8h-18h',
      'hours_en': '8am-6pm',
      'price_fr': '150 DH',
      'price_en': '150 MAD',
      'price_level': 2,
      'address_fr': 'Rue Yves Saint Laurent',
      'address_en': 'Yves Saint Laurent Street',
      'rating': 4.6,
      'reviews_count': 1,
      'tags': ['jardin'],
      'image_url': '',
      'image_credit': '',
    };
  }
  if (path == '/admin/chunks') {
    return {
      'id': 'chunk-1',
      'place_id': 'jardin-majorelle',
      'place_name_fr': 'Jardin Majorelle',
      'place_name_en': 'Majorelle Garden',
      'city': 'Marrakech',
      'category': 'nature',
      'lang': 'fr',
      'content': 'Un jardin remarquable au cœur de Marrakech.',
      'created_at': '2026-01-01T10:00:00Z',
    };
  }
  return {
    'id': 'review-1',
    'place_id': 'jardin-majorelle',
    'place_name_fr': 'Jardin Majorelle',
    'place_name_en': 'Majorelle Garden',
    'author_email': 'voyageur@example.test',
    'rating': 4,
    'comment': 'Très belle visite.',
    'created_at': '2026-02-01T10:00:00Z',
    'moderation_status': 'visible',
    'moderated_by': null,
    'moderated_at': null,
  };
}

AdminService _dataService() {
  return AdminService(
    baseUrl: 'http://api.test',
    client: MockClient((request) async {
      final path = request.url.path;
      if (path == '/admin/me') {
        return _json({'ok': true, 'email': 'admin@example.test'});
      }
      if (request.method == 'GET' &&
          (path == '/admin/places' ||
              path == '/admin/chunks' ||
              path == '/admin/reviews')) {
        return _json([_adminData(path)]);
      }
      return _json({'detail': 'not found'}, 404);
    }),
    tokenProvider: () async => 'jeton-admin',
  );
}

void main() {
  testWidgets('mode démo : accès admin refusé, aucun appel réseau', (
    tester,
  ) async {
    var requests = 0;
    final service = AdminService(
      baseUrl: 'http://api.test',
      client: MockClient((request) async {
        requests++;
        return _json({});
      }),
      tokenProvider: () async => 'ne-doit-pas-servir',
    );
    final state = await _stateWith(
      _FakeAuthService(isDemo: true, accessToken: null),
      admin: service,
    );

    await tester.pumpWidget(_app(state, AdminScreen(service: service)));
    await _settle(tester);

    expect(state.isAdmin, isFalse);
    expect(find.text('Accès refusé'), findsOneWidget);
    expect(
      find.textContaining('Espace réservé aux administrateurs'),
      findsOneWidget,
    );
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Jardin Majorelle'), findsNothing);
    expect(requests, 0);
  });

  testWidgets('compte ordinaire : écran admin refusé sans appel réseau', (
    tester,
  ) async {
    var requests = 0;
    final service = AdminService(
      baseUrl: 'http://api.test',
      client: MockClient((request) async {
        requests++;
        return _json({});
      }),
      tokenProvider: () async => 'jeton-utilisateur',
    );
    final state = await _stateWith(
      _FakeAuthService(isAdmin: false),
      admin: service,
    );

    await tester.pumpWidget(_app(state, AdminScreen(service: service)));
    await _settle(tester);

    expect(state.isAdmin, isFalse);
    expect(find.text('Accès refusé'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(requests, 0);
  });

  testWidgets('rôle revendiqué côté client mais refusé par le backend (403)', (
    tester,
  ) async {
    var requests = 0;
    final service = AdminService(
      baseUrl: 'http://api.test',
      client: MockClient((request) async {
        requests++;
        expect(request.url.path, '/admin/me');
        return _json({'detail': 'Accès réservé aux administrateurs.'}, 403);
      }),
      tokenProvider: () async => 'jeton-session',
    );
    final state = await _stateWith(
      _FakeAuthService(isAdmin: true),
      admin: service,
    );

    await tester.pumpWidget(_app(state, AdminScreen(service: service)));
    await _settle(tester);

    expect(state.isAdmin, isTrue);
    expect(find.text('Accès refusé'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Jardin Majorelle'), findsNothing);
    expect(requests, 1);
    expect(state.sessionNotice, isNull);
  });

  testWidgets('session expirée (401) : déconnexion et message dédié', (
    tester,
  ) async {
    final auth = _FakeAuthService(isAdmin: true);
    final service = AdminService(
      baseUrl: 'http://api.test',
      client: MockClient((request) async {
        return _json({'detail': 'invalid JWT'}, 401);
      }),
      tokenProvider: () async => 'jeton-expire',
      refreshSession: () async => false,
    );
    final state = await _stateWith(auth, admin: service);

    await tester.pumpWidget(_app(state, AdminScreen(service: service)));
    await _settle(tester);

    expect(auth.signedOut, isTrue);
    expect(state.isLoggedIn, isFalse);
    expect(state.sessionNotice, 'session_expired');
    expect(find.textContaining('Session expirée'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('administrateur vérifié : onglets et données du backend', (
    tester,
  ) async {
    final service = AdminService(
      baseUrl: 'http://api.test',
      client: MockClient((request) async {
        final path = request.url.path;
        if (path == '/admin/me') {
          return _json({'ok': true, 'email': 'admin@example.test'});
        }
        return _json([_adminData(path)]);
      }),
      tokenProvider: () async => 'jeton-admin',
    );
    final state = await _stateWith(
      _FakeAuthService(isAdmin: true, currentEmail: 'admin@example.test'),
      admin: service,
    );

    await tester.pumpWidget(_app(state, AdminScreen(service: service)));
    await _settle(tester);

    expect(find.text('Administration'), findsWidgets);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Jardin Majorelle'), findsOneWidget);
    expect(find.text('1 lieu'), findsOneWidget);

    await tester.tap(find.text('Documents RAG'));
    await _settle(tester);
    expect(
      find.text('Un jardin remarquable au cœur de Marrakech.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Avis'));
    await _settle(tester);
    expect(find.text('Très belle visite.'), findsOneWidget);
    expect(find.text('voyageur@example.test'), findsOneWidget);
    expect(find.text('Visible'), findsOneWidget);
  });

  testWidgets(
    'mobile 390×844 : onglets, données et formulaire sans débordement',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = _dataService();
      final state = await _stateWith(
        _FakeAuthService(isAdmin: true),
        admin: service,
      );
      await tester.pumpWidget(_app(state, AdminScreen(service: service)));
      await _settle(tester);

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('Jardin Majorelle'), findsOneWidget);

      await tester.tap(find.text('Documents RAG'));
      await _settle(tester);
      expect(
        find.text('Un jardin remarquable au cœur de Marrakech.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Avis'));
      await _settle(tester);
      expect(find.text('Très belle visite.'), findsOneWidget);

      await tester.tap(find.text('Lieux'));
      await _settle(tester);
      await tester.tap(find.text('Ajouter un lieu'));
      await _settle(tester);
      expect(find.text('Nouveau lieu'), findsOneWidget);
      for (
        var i = 0;
        i < 8 && find.text('Enregistrer').evaluate().isEmpty;
        i++
      ) {
        await tester.dragFrom(const Offset(195, 520), const Offset(0, -500));
        await tester.pump();
      }
      expect(find.text('Enregistrer'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('large 1024×768 : navigation par rail latéral', (tester) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final service = _dataService();
    final state = await _stateWith(
      _FakeAuthService(isAdmin: true),
      admin: service,
    );
    await tester.pumpWidget(_app(state, AdminScreen(service: service)));
    await _settle(tester);

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Jardin Majorelle'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('profil : l\'entrée admin est masquée aux comptes ordinaires', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = await _stateWith(_FakeAuthService(isAdmin: false));
    await tester.pumpWidget(_app(state, const ProfileTab()));
    await _settle(tester);

    expect(state.isAdmin, isFalse);
    expect(find.text('Espace administrateur'), findsNothing);
    expect(find.text('Ouvrir l\'administration'), findsNothing);
  });

  testWidgets('profil : l\'entrée admin est proposée aux administrateurs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = await _stateWith(_FakeAuthService(isAdmin: true));
    await tester.pumpWidget(_app(state, const ProfileTab()));
    await _settle(tester);

    expect(state.isAdmin, isTrue);
    expect(find.text('Espace administrateur'), findsOneWidget);
    expect(find.text('Ouvrir l\'administration'), findsOneWidget);
  });
}
