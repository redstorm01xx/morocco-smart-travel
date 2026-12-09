import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../data/places_repository.dart';
import '../data/seed_reviews.dart';
import '../models/chat_message.dart';
import '../models/place.dart';
import '../models/review.dart';
import '../models/user_preferences.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/recommendation_service.dart';
import '../services/storage_service.dart';

/// État global de l'application : session, préférences, favoris, avis et
/// historique de conversation. Alimente les écrans de la maquette et
/// délègue au backend FastAPI (chat RAG, similaires) avec repli local.
class AppState extends ChangeNotifier {
  final StorageService storage;
  final AuthService authService;
  final PlacesRepository placesRepository;
  final ApiClient apiClient;

  AppState({
    required this.storage,
    required this.authService,
    PlacesRepository? placesRepository,
    ApiClient? apiClient,
  })  : placesRepository = placesRepository ?? PlacesRepository(),
        apiClient = apiClient ?? ApiClient();

  bool _initialized = false;
  bool get initialized => _initialized;

  String? _userEmail;
  String? get userEmail => _userEmail;
  bool get isDemoMode => authService.isDemo;
  bool get isLoggedIn => _userEmail != null;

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
    final all = [...seedReviews, ..._userReviews]
        .where((r) => r.placeId == placeId)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return all;
  }

  Future<void> init({List<Place>? placesOverride}) async {
    _places = placesOverride ?? await placesRepository.load();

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

    final session = authService.currentEmail ?? storage.sessionEmail;
    if (session != null && session.isNotEmpty) {
      _userEmail = session;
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
    await storage.saveSessionEmail(result.email);
    notifyListeners();
    return result;
  }

  Future<AuthResult> register(
    String email,
    String password,
    bool consent,
  ) async {
    final result =
        await authService.signUp(email: email, password: password, consent: consent);
    if (result.sessionCreated) {
      _userEmail = result.email;
      await storage.saveSessionEmail(result.email);
      notifyListeners();
    }
    return result;
  }

  Future<void> logout() async {
    await authService.signOut();
    _userEmail = null;
    notifyListeners();
  }

  // ------------------------------------------------------- préférences (F02)
  Future<void> savePreferences(UserPreferences prefs,
      {bool onboardingDone = true}) async {
    _preferences = prefs;
    await storage.savePreferencesJson(jsonEncode(prefs.toJson()));
    await storage.setOnboardingDone(onboardingDone);
    notifyListeners();
  }

  bool get onboardingDone => storage.onboardingDone;

  Future<void> setLanguage(String language) async {
    _preferences = _preferences.copyWith(language: language);
    await storage.savePreferencesJson(jsonEncode(_preferences.toJson()));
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
    notifyListeners();
  }

  // ---------------------------------------------------------------- avis (F08)
  Future<void> addReview({
    required String placeId,
    required int rating,
    required String comment,
  }) async {
    final review = Review(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      placeId: placeId,
      author: _userEmail ?? 'visiteur',
      rating: rating.clamp(1, 5),
      comment: comment.trim(),
      createdAt: DateTime.now(),
    );
    _userReviews = [review, ..._userReviews];
    await storage
        .saveReviewsJson(_userReviews.map((r) => r.toJson()).toList());
    notifyListeners();
  }

  // ------------------------------------------------------------- chat (F04)
  Future<void> sendChat(String question, {String? city}) async {
    final text = question.trim();
    if (text.isEmpty || chatLoading) return;
    _chatHistory.add(ChatMessage(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      isUser: true,
      text: text,
      createdAt: DateTime.now(),
    ));
    chatLoading = true;
    notifyListeners();
    await _persistChat();

    ({String answer, List<ChatSource> sources}) result;
    final remote = await apiClient.chat(
      question: text,
      city: city,
      language: _preferences.language,
      profile: _preferences,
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
      );
    }

    _chatHistory.add(ChatMessage(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      isUser: false,
      text: result.answer,
      sources: result.sources,
      createdAt: DateTime.now(),
    ));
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
    await storage
        .saveChatHistoryJson(_chatHistory.map((m) => m.toJson()).toList());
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
