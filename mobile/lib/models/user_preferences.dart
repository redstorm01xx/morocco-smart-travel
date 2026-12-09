/// Profil de préférences de l'utilisateur (F02) : centres d'intérêt,
/// budget, durée du séjour, rythme, langue. Sérialisable pour le stockage
/// local et pour l'envoi au backend RAG.
class UserPreferences {
  final List<String> interests;
  final String? budget;
  final String? stayDuration;
  final String? rhythm;
  final String language; // 'fr' | 'en'

  const UserPreferences({
    this.interests = const [],
    this.budget,
    this.stayDuration,
    this.rhythm,
    this.language = 'fr',
  });

  bool get isEn => language == 'en';

  UserPreferences copyWith({
    List<String>? interests,
    String? budget,
    String? stayDuration,
    String? rhythm,
    String? language,
  }) {
    return UserPreferences(
      interests: interests ?? this.interests,
      budget: budget ?? this.budget,
      stayDuration: stayDuration ?? this.stayDuration,
      rhythm: rhythm ?? this.rhythm,
      language: language ?? this.language,
    );
  }

  Map<String, dynamic> toJson() => {
        'interests': interests,
        'budget': budget,
        'stay_duration': stayDuration,
        'rhythm': rhythm,
        'language': language,
      };

  /// Forme attendue par le backend FastAPI (`UserProfile`).
  Map<String, dynamic> toApiJson() => {
        'interests': interests,
        'budget': budget,
        'stay_duration': stayDuration,
        'rhythm': rhythm,
      };

  factory UserPreferences.fromJson(Map<String, dynamic> json) {
    return UserPreferences(
      interests:
          ((json['interests'] as List?) ?? const []).map((e) => e.toString()).toList(),
      budget: json['budget'] as String?,
      stayDuration: json['stay_duration'] as String?,
      rhythm: json['rhythm'] as String?,
      language: json['language'] as String? ?? 'fr',
    );
  }
}
