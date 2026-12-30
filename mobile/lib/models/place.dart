/// Lieu touristique (F03). Correspond au document-source structuré
/// `data/places.json`, découpé par lieu côté backend RAG.
class Place {
  final String id;
  final String nameFr;
  final String nameEn;
  final String city;
  final String category;
  final String descriptionFr;
  final String descriptionEn;
  final String hoursFr;
  final String hoursEn;
  final String priceFr;
  final String priceEn;
  final int priceLevel;
  final String addressFr;
  final String addressEn;
  final double rating;
  final int reviewsCount;
  final double? latitude;
  final double? longitude;
  final List<String> tags;

  /// Photo réelle propre au lieu : URL distante (Wikimedia Commons,
  /// stockable dans Supabase) et crédit auteur/licence associé.
  final String imageUrl;
  final String imageCredit;

  const Place({
    required this.id,
    required this.nameFr,
    required this.nameEn,
    required this.city,
    required this.category,
    required this.descriptionFr,
    required this.descriptionEn,
    required this.hoursFr,
    required this.hoursEn,
    required this.priceFr,
    required this.priceEn,
    required this.priceLevel,
    required this.addressFr,
    required this.addressEn,
    required this.rating,
    required this.reviewsCount,
    this.latitude,
    this.longitude,
    required this.tags,
    this.imageUrl = '',
    this.imageCredit = '',
  });

  bool get hasPhoto => imageUrl.isNotEmpty;

  /// Copie locale embarquée de la photo (dossier `images/places`, nommé par id,
  /// générée par backend/scripts/fetch_place_photos.py), affichée en
  /// priorité pour fonctionner hors-ligne.
  String get imageAsset => 'assets/images/places/$id.jpg';

  String name(bool en) => en ? (nameEn.isEmpty ? nameFr : nameEn) : nameFr;

  String description(bool en) => en
      ? (descriptionEn.isEmpty ? descriptionFr : descriptionEn)
      : descriptionFr;

  String hours(bool en) => en ? hoursEn : hoursFr;

  String price(bool en) => en ? (priceEn.isEmpty ? priceFr : priceEn) : priceFr;

  String address(bool en) =>
      en ? (addressEn.isEmpty ? addressFr : addressEn) : addressFr;

  /// Texte complet utilisé par la recherche et le RAG local.
  String searchableText() => [
    nameFr,
    nameEn,
    city,
    category,
    descriptionFr,
    descriptionEn,
    hoursFr,
    priceFr,
    addressFr,
    ...tags,
  ].join(' ').toLowerCase();

  factory Place.fromJson(Map<String, dynamic> json) {
    return Place(
      id: json['id'] as String,
      nameFr: json['name_fr'] as String? ?? '',
      nameEn: json['name_en'] as String? ?? '',
      city: json['city'] as String? ?? '',
      category: json['category'] as String? ?? 'culture',
      descriptionFr: json['description_fr'] as String? ?? '',
      descriptionEn: json['description_en'] as String? ?? '',
      hoursFr: json['hours_fr'] as String? ?? '',
      hoursEn: json['hours_en'] as String? ?? '',
      priceFr: json['price_fr'] as String? ?? '',
      priceEn: json['price_en'] as String? ?? '',
      priceLevel: (json['price_level'] as num? ?? 1).toInt(),
      addressFr: json['address_fr'] as String? ?? '',
      addressEn: json['address_en'] as String? ?? '',
      rating: (json['rating'] as num? ?? 0).toDouble(),
      reviewsCount: (json['reviews_count'] as num? ?? 0).toInt(),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      tags: ((json['tags'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      imageUrl: json['image_url'] as String? ?? '',
      imageCredit: json['image_credit'] as String? ?? '',
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is Place && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
