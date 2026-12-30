import '../models/chat_message.dart';
import '../models/place.dart';
import '../models/user_preferences.dart';
import 'chat_intent_engine.dart';

/// Moteur local de recommandation et de réponse ancrée, miroir côté mobile
/// du backend FastAPI :
/// - démarrage à froid (F06) : score selon centres d'intérêt + budget ;
/// - item-based (F05) : similarité lieu↔lieu sur catégorie, ville et tags
///   (le backend utilise la similarité cosinus entre embeddings) ;
/// - repli RAG local (F04) quand le backend est injoignable : recherche
///   lexicale dans les descriptions, réponse uniquement sur les lieux
///   retrouvés, sources citées — aucune invention.
class RecommendationService {
  static double coldStartScore(Place place, UserPreferences profile) {
    var score = 0.0;
    if (profile.interests.contains(place.category)) {
      score += 3.0;
    }
    final tags = place.tags.join(' ').toLowerCase();
    for (final interest in profile.interests) {
      if (tags.contains(interest)) score += 0.5;
    }
    if (profile.budget == 'economique' && place.priceLevel <= 1) {
      score += 1.0;
    } else if (profile.budget == 'economique' && place.priceLevel >= 3) {
      score -= 1.0;
    }
    score += place.rating / 10.0;
    return score;
  }

  static List<Place> coldStart(
    List<Place> places,
    UserPreferences profile, {
    String? city,
    int limit = 6,
  }) {
    final filtered = city == null
        ? places
        : places.where((p) => p.city == city).toList();
    final scored = filtered.map((p) => (coldStartScore(p, profile), p)).toList()
      ..sort((a, b) => b.$1.compareTo(a.$1));
    return scored.take(limit).map((e) => e.$2).toList();
  }

  static List<Place> similar(
    Place source,
    List<Place> places, {
    int limit = 5,
  }) {
    final scored = <(double, Place)>[];
    for (final place in places) {
      if (place.id == source.id) continue;
      var score = 0.0;
      if (place.category == source.category) score += 3.0;
      if (place.city == source.city) score += 1.5;
      final sharedTags = place.tags
          .toSet()
          .intersection(source.tags.toSet())
          .length;
      score += sharedTags * 1.0;
      score += place.rating / 10.0;
      scored.add((score, place));
    }
    scored.sort((a, b) => b.$1.compareTo(a.$1));
    return scored.take(limit).map((e) => e.$2).toList();
  }

  /// Recherche lexicale (repli local du RAG) : compte les mots de la question
  /// présents dans le texte du lieu, bonus ville/catégorie. Les accents et la
  /// casse sont neutralisés des deux côtés pour retrouver « medina » comme
  /// « médina ».
  static List<(Place, double)> localSearch(
    String question,
    List<Place> places, {
    String? city,
    List<String>? allowedCities,
    int limit = 4,
  }) {
    final tokens = ChatIntentEngine.normalize(question)
        .split(RegExp(r'[^a-z0-9]+'))
        .where((t) => t.length > 2)
        .toList();
    if (tokens.isEmpty) return [];
    final scored = <(Place, double)>[];
    final wantedCities = allowedCities != null
        ? allowedCities.map(ChatIntentEngine.normalize).toSet()
        : (city == null ? null : {ChatIntentEngine.normalize(city)});
    for (final place in places) {
      if (wantedCities != null &&
          !wantedCities.contains(ChatIntentEngine.normalize(place.city))) {
        continue;
      }
      final text = ChatIntentEngine.normalize(place.searchableText());
      var hits = 0;
      for (final token in tokens) {
        if (text.contains(token)) hits++;
      }
      if (hits == 0) continue;
      var score = hits.toDouble();
      final normalizedCity = ChatIntentEngine.normalize(place.city);
      if (tokens.any((t) => normalizedCity.contains(t))) {
        score += 1.0;
      }
      scored.add((place, score));
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    return scored.take(limit).toList();
  }

  /// Réponse locale (repli hors-ligne), construite uniquement à partir des
  /// lieux retrouvés, avec sources citées (même contrat que le backend).
  ///
  /// Les règles d'intention, de langue et de suivi sont celles de
  /// [ChatIntentEngine] (miroir de `backend/app/conversation.py`) : une
  /// salutation, une présentation, un rappel de prénom ou une question hors
  /// périmètre ne déclenche aucune recherche et ne cite aucun lieu ; seule
  /// une question touristique (ou son suivi court) interroge le guide.
  static ({String answer, List<ChatSource> sources}) localChatAnswer({
    required String question,
    required List<Place> places,
    required UserPreferences profile,
    String? city,
    List<Map<String, String>> history = const [],
  }) {
    final en = profile.isEn;
    final analysis = ChatIntentEngine.analyseTurn(
      question,
      history: history,
      lang: en ? 'en' : 'fr',
    );
    if (analysis.intent != 'tourism') {
      return (answer: analysis.reply ?? '', sources: const []);
    }

    final query = analysis.retrievalQuery ?? question.trim();
    // Même priorité que le backend : les villes nommées dans la question
    // priment sur la puce sélectionnée, et seules ces villes sont autorisées.
    final mentioned = ChatIntentEngine.mentionedCities(question);
    final fallbackCity = analysis.fallbackCity ?? city;
    final cities = mentioned.isNotEmpty ? mentioned : [?fallbackCity];
    List<(Place, double)> found;
    if (cities.length > 1) {
      final perCity = cities
          .map((name) => localSearch(query, places, city: name, limit: 2))
          .toList();
      found = [
        for (var rank = 0; rank < 2; rank++)
          for (final rows in perCity)
            if (rank < rows.length) rows[rank],
      ].take(4).toList();
    } else {
      found = localSearch(
        query,
        places,
        city: cities.isEmpty ? null : cities.first,
      );
    }
    if (found.isEmpty) {
      return (answer: ChatIntentEngine.noSourceReply(en), sources: const []);
    }

    final lines = <String>[
      en ? 'Based on the guide, here is what best matches your question:' : 'D\'après le guide, voici ce qui correspond le mieux à votre question :',
    ];
    final sources = <ChatSource>[];
    for (var i = 0; i < found.length; i++) {
      final place = found[i].$1;
      lines.add('');
      lines.add(
        '[${i + 1}] ${place.name(en)} (${place.city}) — ${place.description(en)}',
      );
      lines.add(
        en
            ? '    Practical info: ${place.hours(en)}; ${place.price(en)}.'
            : '    Infos pratiques : ${place.hours(en)} ; ${place.price(en)}.',
      );
      sources.add(
        ChatSource(
          placeId: place.id,
          nameFr: place.nameFr,
          nameEn: place.nameEn,
          city: place.city,
          category: place.category,
          score: found[i].$2,
        ),
      );
    }

    final top = found.first.$1;
    final notes = <String>[];
    if (profile.interests.contains(top.category)) {
      notes.add(
        en
            ? '"${top.name(en)}" matches your interests.'
            : '« ${top.name(en)} » correspond à vos centres d\'intérêt.',
      );
    }
    if (profile.budget == 'economique' && top.priceLevel == 0) {
      notes.add(
        en
            ? 'Free entry: suitable for a tight budget.'
            : 'Entrée gratuite : adapté à un budget économique.',
      );
    }
    if (notes.isNotEmpty) {
      lines.add('');
      lines.add(notes.join(' '));
    }

    return (answer: lines.join('\n'), sources: sources);
  }
}
