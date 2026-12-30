import 'package:flutter_test/flutter_test.dart';
import 'package:morocco_smart_travel/models/place.dart';
import 'package:morocco_smart_travel/models/user_preferences.dart';
import 'package:morocco_smart_travel/services/recommendation_service.dart';

Place _place({
  required String id,
  required String city,
  required String category,
  List<String> tags = const [],
  double rating = 4.5,
  int priceLevel = 0,
}) {
  return Place(
    id: id,
    nameFr: 'Lieu $id',
    nameEn: 'Place $id',
    city: city,
    category: category,
    descriptionFr: 'Description du lieu $id, jardin et médina à visiter.',
    descriptionEn: 'Description of place $id.',
    hoursFr: 'Tous les jours',
    hoursEn: 'Daily',
    priceFr: 'Gratuit',
    priceEn: 'Free',
    priceLevel: priceLevel,
    addressFr: city,
    addressEn: city,
    rating: rating,
    reviewsCount: 100,
    tags: tags,
  );
}

void main() {
  final catalog = [
    _place(id: 'a', city: 'Agadir', category: 'plage', tags: ['mer', 'soleil']),
    _place(id: 'b', city: 'Agadir', category: 'culture', priceLevel: 2),
    _place(id: 'c', city: 'Fès', category: 'plage', tags: ['mer']),
    _place(id: 'd', city: 'Agadir', category: 'nature', tags: ['parc']),
  ];

  test(
    'Démarrage à froid : la plage passe première à Agadir pour un profil plage',
    () {
      final result = RecommendationService.coldStart(
        catalog,
        const UserPreferences(interests: ['plage'], budget: 'economique'),
        city: 'Agadir',
      );
      expect(result.first.id, 'a');
      expect(result.every((p) => p.city == 'Agadir'), isTrue);
    },
  );

  test('Item-based local : jamais le lieu source, similaires d\'abord', () {
    final similar = RecommendationService.similar(catalog[0], catalog);
    expect(similar.map((p) => p.id), isNot(contains('a')));
    // Même catégorie (plage, à Fès) ou même ville (nature, à Agadir).
    expect(similar.first.id, anyOf('c', 'd'));
  });

  test('Repli RAG local : sources citées et refus hors domaine', () {
    const profile = UserPreferences(interests: ['plage']);
    final hit = RecommendationService.localChatAnswer(
      question: 'Une plage à Agadir ?',
      places: catalog,
      profile: profile,
      city: 'Agadir',
    );
    expect(hit.sources, isNotEmpty);
    expect(hit.sources.first.placeId, 'a');
    expect(hit.answer, contains('[1]'));

    final miss = RecommendationService.localChatAnswer(
      question: 'zzz qqq www',
      places: catalog,
      profile: profile,
      city: 'Agadir',
    );
    expect(miss.sources, isEmpty);
    expect(miss.answer, contains('pas trouvé'));
  });

  test('Place.fromJson lit le format du document-source', () {
    final place = Place.fromJson({
      'id': 'jemaa-el-fna',
      'name_fr': 'Place Jemaa El-Fna',
      'name_en': 'Jemaa el-Fna Square',
      'city': 'Marrakech',
      'category': 'culture',
      'description_fr': 'Place mythique.',
      'description_en': 'Legendary square.',
      'hours_fr': 'Toute la journée',
      'hours_en': 'All day',
      'price_fr': 'Gratuit',
      'price_en': 'Free',
      'price_level': 0,
      'address_fr': 'Médina',
      'address_en': 'Medina',
      'rating': 4.8,
      'reviews_count': 5210,
      'tags': ['médina'],
      'image_url': 'https://upload.wikimedia.org/jemaa.jpg',
      'image_credit': 'Auteur · CC-BY · Wikimedia Commons',
    });
    expect(place.nameFr, 'Place Jemaa El-Fna');
    expect(place.name(false), 'Place Jemaa El-Fna');
    expect(place.name(true), 'Jemaa el-Fna Square');
    expect(place.tags, ['médina']);
    expect(place.imageUrl, 'https://upload.wikimedia.org/jemaa.jpg');
    expect(place.imageCredit, contains('Wikimedia Commons'));
    expect(place.hasPhoto, isTrue);
    expect(place.imageAsset, 'assets/images/places/jemaa-el-fna.jpg');
  });
}
