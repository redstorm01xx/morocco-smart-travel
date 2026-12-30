/// Avis publié sur un lieu (F08).
class Review {
  final String id;
  final String placeId;
  final String author;
  final int rating; // 1..5
  final String comment;
  final DateTime createdAt;

  const Review({
    required this.id,
    required this.placeId,
    required this.author,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'place_id': placeId,
    'author': author,
    'rating': rating,
    'comment': comment,
    'created_at': createdAt.toIso8601String(),
  };

  factory Review.fromJson(Map<String, dynamic> json) {
    return Review(
      id:
          json['id'] as String? ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      placeId: json['place_id'] as String? ?? '',
      author: json['author'] as String? ?? '',
      rating: (json['rating'] as num? ?? 5).toInt().clamp(1, 5),
      comment: json['comment'] as String? ?? '',
      createdAt:
          DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
