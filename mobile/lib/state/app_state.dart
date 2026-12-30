import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../data/places_repository.dart';
import '../data/seed_reviews.dart';
import '../models/chat_message.dart';
import '../models/place.dart';
import '../models/review.dart';
import '../models/user_preferences.dart';
import '../services/admin_service.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/chat_intent_engine.dart';
import '../services/recommendation_service.dart';
import '../services/storage_service.dart';
import '../services/supabase_user_data_service.dart';

/// État global de l'application : session, préférences, favoris, avis et
/// historique de conversation. Alimente les écrans de la maquette et
/// délègue au backend FastAPI (chat RAG, similaires) avec repli local.
class AppState extends ChangeNotifier {
  final StorageService storage;
  final AuthService authService;
  final PlacesRepository placesRepository;
  final ApiClient apiClient;
  final SupabaseUserDataService? supabaseUserData;
  late final AdminService adminService;

  AppState({
    required this.storage,
    required this.authService,
    PlacesRepository? placesRepository,
    ApiClient? apiClient,
    AdminService? adminService,
    this.supabaseUserData,
  }) : placesRepository = placesRepository ?? PlacesRepository(),
       apiClient = apiClient ?? ApiClient() {
    this.adminService =
        adminService ??
        AdminService(
          tokenProvider: () async => authService.accessToken,
          refreshSession: () async => authService.refreshSession(),
        );
  }

  bool _initialized = false;
  bool get initialized => _initialized;

  String? _userEmail;
  String? get userEmail => _userEmail;
  bool get isDemoMode => authService.isDemo;
  bool get isLoggedIn => _userEmail != null;

  /// Clé de traduction d'un message à afficher sur l'écran de connexion
  /// (ex. `session_expired` après une session administrateur expirée).
  String? _sessionNotice;
  String? get sessionNotice => _sessionNotice;

  void clearSessionNotice() {
    if (_sessionNotice == null) return;
    _sessionNotice = null;
    notifyListeners();
  }

  /// Rôle administrateur côté client, lu dans `app_metadata` de la session
  /// Supabase (jamais `user_metadata`). Sert uniquement à garder l'entrée et
  /// les écrans d'administration : le backend revérifie toujours le rôle
  /// avant chaque opération. Toujours faux en mode démo local.
  bool get isAdmin => !isDemoMode && authService.isAdmin;

  List<Place> _places = [];
  List<Place> get places => _places;

  UserPreferences _preferences = const UserPreferences();
  UserPreferences get preferences => _preferences;

  Set<String> _favoriteIds = {};
  Set<String> get favoriteIds => _favoriteIds;
  bool isFavorite(String placeId) => _favoriteIds.contains(placeId);

  List<Review> _userReviews = [];
  List<Review> get userReviews => _userReviews;

  final List<ChatMessage> _chatHistory = [];
  List<ChatMessage> get chatHistory => List.unmodifiable(_chatHistory);

  String _selectedCity = 'Marrakech';
  String get selectedCity => _selectedCity;

  void setSelectedCity(String city) {
    _selectedCity = city;
    notifyListeners();
  }

  bool? apiOnline;
  bool chatLoading = false;

  Place? placeById(String id) {
    for (final place in _places) {
      if (place.id == id) return place;
    }
    return null;
  }

  List<Place> favoritePlaces() =>
      _places.where((p) => _favoriteIds.contains(p.id)).toList();

  List<Review> reviewsFor(String placeId) {
    final all =
        [
            ...seedReviews,
            ..._userReviews,
          ].where((r) => r.placeId == placeId).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return all;
  }

  Future<void> init({List<Place>? placesOverride}) async {
    _places = placesOverride ?? await placesRepository.load();
    if (supabaseUserData != null) {
      try {
        final remotePlaces = await supabaseUserData!.loadPlaces();
        if (remotePlaces.isNotEmpty) _places = remotePlaces;
      } catch (_) {
        // Le catalogue embarqué reste le repli hors connexion.
      }
    }

    final prefsRaw = storage.preferencesJson;
    if (prefsRaw != null && prefsRaw.isNotEmpty) {
      try {
        _preferences = UserPreferences.fromJson(
          Map<String, dynamic>.from(jsonDecode(prefsRaw) as Map),
        );
      } catch (_) {
        _preferences = const UserPreferences();
      }
    }

    _favoriteIds = storage.favorites;
    _userReviews = storage.userReviews.map(Review.fromJson).toList();
    _chatHistory
      ..clear()
      ..addAll(storage.chatHistory.map(ChatMessage.fromJson));

    // En mode Supabase, la session fait autorité : on ne restaure jamais un
    // e-mail issu du cache local si la session Supabase a expiré ou été
    // invalidée, sous peine d'afficher un état « connecté » sans jeton valide.
    final session = authService.isDemo
        ? (authService.currentEmail ?? storage.sessionEmail)
        : authService.currentEmail;
    if (session != null && session.isNotEmpty) {
      _userEmail = session;
    }

    if (supabaseUserData != null && _userEmail != null) {
      try {
        final remote = await supabaseUserData!.load();
        if (remote != null) {
          _preferences = remote.preferences;
          _favoriteIds = remote.favoriteIds;
          _userReviews = remote.reviews;
        }
      } catch (_) {
        // Le cache local garde l'application utilisable si Supabase est
        // temporairement indisponible ou si le profil n'existe pas encore.
      }
    }

    _initialized = true;
    notifyListeners();

    // État du backend (non bloquant) : pilote la bascule RAG distant/local.
    apiOnline = await apiClient.health();
    notifyListeners();
  }

  // ------------------------------------------------------------- auth (F01)
  Future<AuthResult> login(String email, String password) async {
    final result = await authService.signIn(email: email, password: password);
    _userEmail = result.email;
    _sessionNotice = null;
    await storage.saveSessionEmail(result.email);
    await _loadSupabaseUserData();
    notifyListeners();
    return result;
  }

  Future<AuthResult> register(
    String email,
    String password,
    bool consent,
  ) async {
    final result = await authService.signUp(
      email: email,
      password: password,
      consent: consent,
    );
    if (result.sessionCreated) {
      _userEmail = result.email;
      await storage.saveSessionEmail(result.email);
      if (supabaseUserData != null) {
        try {
          await supabaseUserData!.saveProfile(
            _preferences,
            consentGiven: consent,
          );
        } catch (_) {
          // Le profil sera créé à la prochaine sauvegarde des préférences.
        }
      }
      notifyListeners();
    }
    return result;
  }

  Future<void> _loadSupabaseUserData() async {
    if (supabaseUserData == null) return;
    try {
      final remote = await supabaseUserData!.load();
      if (remote == null) return;
      _preferences = remote.preferences;
      _favoriteIds = remote.favoriteIds;
      _userReviews = remote.reviews;
    } catch (_) {
      // Conserver le cache local si la synchronisation échoue.
    }
  }

  Future<void> logout() async {
    await authService.signOut();
    _userEmail = null;
    if (supabaseUserData != null) {
      _favoriteIds = {};
      _userReviews = [];
      _preferences = const UserPreferences();
    }
    notifyListeners();
  }

  /// Déconnexion forcée après expiration / invalidation de la session
  /// (retour 401 de l'API d'administration). L'écran de connexion affiche
  /// alors un message clair via [sessionNotice].
  Future<void> expireSession() async {
    _sessionNotice = 'session_expired';
    _userEmail = null;
    notifyListeners();
    await logout();
  }

  /// Resynchronise les données Supabase au retour de l'application au premier
  /// plan (après une coupure réseau ou une mise en veille prolongée).
  Future<void> resync() async {
    if (supabaseUserData == null) return;
    try {
      final remotePlaces = await supabaseUserData!.loadPlaces();
      if (remotePlaces.isNotEmpty) _places = remotePlaces;
    } catch (_) {
      // Le catalogue embarqué reste disponible si Supabase est injoignable.
    }
    if (_userEmail != null) await _loadSupabaseUserData();
    apiOnline = await apiClient.health();
    notifyListeners();
  }

  /// Synchronise l'état de l'application avec les changements de session
  /// Supabase (jeton renouvelé, déconnexion côté serveur, connexion).
  Future<void> syncAuthState({required sb.AuthChangeEvent event}) async {
    if (authService.isDemo) return;
    _userEmail = authService.currentEmail;
    if (event == sb.AuthChangeEvent.signedOut) {
      _userEmail = null;
      _favoriteIds = {};
      _userReviews = [];
      _preferences = const UserPreferences();
      _sessionNotice = 'session_expired';
    } else if (event == sb.AuthChangeEvent.signedIn ||
        event == sb.AuthChangeEvent.tokenRefreshed) {
      _sessionNotice = null;
      if (_userEmail != null) await _loadSupabaseUserData();
    }
    notifyListeners();
  }

  // ------------------------------------------------------- préférences (F02)
  Future<void> savePreferences(
    UserPreferences prefs, {
    bool onboardingDone = true,
  }) async {
    _preferences = prefs;
    await storage.savePreferencesJson(jsonEncode(prefs.toJson()));
    await storage.setOnboardingDone(onboardingDone);
    if (supabaseUserData != null && isLoggedIn) {
      try {
        await supabaseUserData!.saveProfile(prefs, consentGiven: true);
      } catch (_) {
        // Le cache local reste disponible hors connexion.
      }
    }
    notifyListeners();
  }

  bool get onboardingDone => storage.onboardingDone;

  Future<void> setLanguage(String language) async {
    _preferences = _preferences.copyWith(language: language);
    await storage.savePreferencesJson(jsonEncode(_preferences.toJson()));
    if (supabaseUserData != null && isLoggedIn) {
      try {
        await supabaseUserData!.saveProfile(_preferences, consentGiven: true);
      } catch (_) {
        // Le cache local reste disponible hors connexion.
      }
    }
    notifyListeners();
  }

  // ------------------------------------------------------------ favoris (F07)
  Future<void> toggleFavorite(String placeId) async {
    if (_favoriteIds.contains(placeId)) {
      _favoriteIds.remove(placeId);
    } else {
      _favoriteIds.add(placeId);
    }
    await storage.saveFavorites(_favoriteIds);
    if (supabaseUserData != null && isLoggedIn) {
      try {
        await supabaseUserData!.setFavorite(
          placeId,
          _favoriteIds.contains(placeId),
        );
      } catch (_) {
        // Garder le changement local si le réseau est indisponible.
      }
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------- avis (F08)
  Future<void> addReview({
    required String placeId,
    required int rating,
    required String comment,
  }) async {
    var review = Review(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      placeId: placeId,
      author: _userEmail ?? 'visiteur',
      rating: rating.clamp(1, 5),
      comment: comment.trim(),
      createdAt: DateTime.now(),
    );
    if (supabaseUserData != null && isLoggedIn) {
      try {
        review =
            await supabaseUserData!.addReview(
              placeId: placeId,
              rating: review.rating,
              comment: review.comment,
            ) ??
            review;
      } catch (_) {
        // Garder l'avis en cache local si Supabase est indisponible.
      }
    }
    _userReviews = [review, ..._userReviews];
    await storage.saveReviewsJson(_userReviews.map((r) => r.toJson()).toList());
    notifyListeners();
  }

  // ------------------------------------------------------------- chat (F04)
  Future<void> sendChat(String question, {String? city}) async {
    final text = question.trim();
    if (text.isEmpty || chatLoading) return;
    // Historique récent (borné, ordonné, rôles user/assistant uniquement)
    // construit AVANT d'ajouter le message courant : il sert au backend et
    // au repli local pour les salutations, le prénom et les questions de suivi.
    final history = ChatIntentEngine.trimHistory([
      for (final message in _chatHistory)
        {
          'role': message.isUser ? 'user' : 'assistant',
          'content': message.text,
        },
    ]);
    _chatHistory.add(
      ChatMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        isUser: true,
        text: text,
        createdAt: DateTime.now(),
      ),
    );
    chatLoading = true;
    notifyListeners();
    await _persistChat();

    ({String answer, List<ChatSource> sources}) result;
    final remote = await apiClient.chat(
      question: text,
      city: city,
      language: _preferences.language,
      profile: _preferences,
      history: history,
    );
    if (remote != null) {
      result = remote;
      apiOnline = true;
    } else {
      apiOnline = false;
      result = RecommendationService.localChatAnswer(
        question: text,
        places: _places,
        profile: _preferences,
        city: city,
        history: history,
      );
    }

    _chatHistory.add(
      ChatMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        isUser: false,
        text: result.answer,
        sources: result.sources,
        createdAt: DateTime.now(),
      ),
    );
    chatLoading = false;
    notifyListeners();
    await _persistChat();
  }

  Future<void> clearChatHistory() async {
    _chatHistory.clear();
    await storage.clearChatHistory();
    notifyListeners();
  }

  Future<void> _persistChat() async {
    await storage.saveChatHistoryJson(
      _chatHistory.map((m) => m.toJson()).toList(),
    );
  }

  // ------------------------------------------------- recommandations (F05/F06)
  List<Place> coldStartSuggestions({String? city, int limit = 6}) {
    return RecommendationService.coldStart(
      _places,
      _preferences,
      city: city ?? selectedCity,
      limit: limit,
    );
  }

  Future<List<Place>> similarPlaces(Place place) async {
    final remote = await apiClient.similar(place.id, _places);
    if (remote != null) return remote;
    return RecommendationService.similar(place, _places);
  }
}
