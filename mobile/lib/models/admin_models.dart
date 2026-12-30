// Modèles de l'espace d'administration (F09) : passages RAG et avis.
// Les lieux réutilisent Place (même format que le document-source).

/// Passage du document-source RAG (`document_chunks`), tel qu'exposé par
/// l'API d'administration (sans le vecteur d'embedding).
class AdminChunk {
  final String id;
  final String placeId;
  final String placeNameFr;
  final String placeNameEn;
  final String city;
  final String category;
  final String lang;
  final String content;
  final String? createdAt;

  const AdminChunk({
    required this.id,
    required this.placeId,
    required this.placeNameFr,
    required this.placeNameEn,
    required this.city,
    required this.category,
    required this.lang,
    required this.content,
    this.createdAt,
  });

  String placeName(bool en) => en
      ? (placeNameEn.isEmpty ? placeNameFr : placeNameEn)
      : (placeNameFr.isEmpty ? placeId : placeNameFr);

  factory AdminChunk.fromJson(Map<String, dynamic> json) {
    return AdminChunk(
      id: json['id']?.toString() ?? '',
      placeId: json['place_id']?.toString() ?? '',
      placeNameFr: json['place_name_fr']?.toString() ?? '',
      placeNameEn: json['place_name_en']?.toString() ?? '',
      city: json['city']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      lang: json['lang']?.toString() ?? 'fr',
      content: json['content']?.toString() ?? '',
      createdAt: json['created_at']?.toString(),
    );
  }
}

/// Avis d'un voyageur sur un lieu, avec son état de modération.
class AdminReview {
  final String id;
  final String placeId;
  final String placeNameFr;
  final String placeNameEn;
  final String? authorEmail;
  final int rating;
  final String comment;
  final String? createdAt;
  final String moderationStatus; // 'visible' | 'hidden'
  final String? moderatedBy;
  final String? moderatedAt;

  const AdminReview({
    required this.id,
    required this.placeId,
    required this.placeNameFr,
    required this.placeNameEn,
    required this.authorEmail,
    required this.rating,
    required this.comment,
    this.createdAt,
    this.moderationStatus = 'visible',
    this.moderatedBy,
    this.moderatedAt,
  });

  bool get isHidden => moderationStatus == 'hidden';

  String placeName(bool en) => en
      ? (placeNameEn.isEmpty ? placeNameFr : placeNameEn)
      : (placeNameFr.isEmpty ? placeId : placeNameFr);

  factory AdminReview.fromJson(Map<String, dynamic> json) {
    return AdminReview(
      id: json['id']?.toString() ?? '',
      placeId: json['place_id']?.toString() ?? '',
      placeNameFr: json['place_name_fr']?.toString() ?? '',
      placeNameEn: json['place_name_en']?.toString() ?? '',
      authorEmail: json['author_email']?.toString(),
      rating: (json['rating'] as num? ?? 0).toInt(),
      comment: json['comment']?.toString() ?? '',
      createdAt: json['created_at']?.toString(),
      moderationStatus: json['moderation_status']?.toString() ?? 'visible',
      moderatedBy: json['moderated_by']?.toString(),
      moderatedAt: json['moderated_at']?.toString(),
    );
  }
}
