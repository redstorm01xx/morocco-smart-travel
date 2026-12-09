/// Source citée par l'assistant RAG (lieu cliquable, F04).
class ChatSource {
  final String placeId;
  final String nameFr;
  final String nameEn;
  final String city;
  final String category;
  final double score;

  const ChatSource({
    required this.placeId,
    required this.nameFr,
    required this.nameEn,
    required this.city,
    required this.category,
    this.score = 0,
  });

  String name(bool en) => en ? (nameEn.isEmpty ? nameFr : nameEn) : nameFr;

  factory ChatSource.fromJson(Map<String, dynamic> json) {
    return ChatSource(
      placeId: json['place_id'] as String? ?? '',
      nameFr: json['name_fr'] as String? ?? '',
      nameEn: json['name_en'] as String? ?? '',
      city: json['city'] as String? ?? '',
      category: json['category'] as String? ?? '',
      score: (json['score'] as num? ?? 0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'place_id': placeId,
        'name_fr': nameFr,
        'name_en': nameEn,
        'city': city,
        'category': category,
        'score': score,
      };
}

/// Message de la conversation avec l'assistant (historique, maquette).
class ChatMessage {
  final String id;
  final bool isUser;
  final String text;
  final List<ChatSource> sources;
  final DateTime createdAt;

  const ChatMessage({
    required this.id,
    required this.isUser,
    required this.text,
    this.sources = const [],
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'is_user': isUser,
        'text': text,
        'sources': sources.map((s) => s.toJson()).toList(),
        'created_at': createdAt.toIso8601String(),
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as String? ?? '',
      isUser: json['is_user'] as bool? ?? false,
      text: json['text'] as String? ?? '',
      sources: ((json['sources'] as List?) ?? const [])
          .map((e) => ChatSource.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
