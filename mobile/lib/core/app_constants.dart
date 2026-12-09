import 'package:flutter/material.dart';

/// Villes couvertes par le guide (cahier des charges §1) et couleurs
/// associées, utilisées pour les visuels générés des lieux.
class AppConstants {
  static const List<String> cities = [
    'Casablanca',
    'Marrakech',
    'Tanger',
    'Fès',
    'Rabat',
    'Agadir',
  ];

  /// Centres d'intérêt / catégories de lieux (F02/F03).
  static const List<String> categories = [
    'culture',
    'nature',
    'gastronomie',
    'artisanat',
    'plage',
    'aventure',
  ];

  static const Map<String, Color> cityColors = {
    'Casablanca': Color(0xFF4A7DD4),
    'Marrakech': Color(0xFFC9502F),
    'Tanger': Color(0xFF2A9D8F),
    'Fès': Color(0xFFC08A2D),
    'Rabat': Color(0xFF7C6BB0),
    'Agadir': Color(0xFF2FA3B8),
  };

  static Color cityColor(String city) =>
      cityColors[city] ?? const Color(0xFF607D8B);

  static IconData categoryIcon(String category) {
    switch (category) {
      case 'culture':
        return Icons.account_balance_outlined;
      case 'nature':
        return Icons.park_outlined;
      case 'gastronomie':
        return Icons.restaurant_outlined;
      case 'artisanat':
        return Icons.storefront_outlined;
      case 'plage':
        return Icons.beach_access_outlined;
      case 'aventure':
        return Icons.explore_outlined;
      default:
        return Icons.place_outlined;
    }
  }

  static String categoryLabel(String category, bool en) {
    const fr = {
      'culture': 'Culture & patrimoine',
      'nature': 'Nature',
      'gastronomie': 'Gastronomie',
      'artisanat': 'Artisanat & souks',
      'plage': 'Plage & mer',
      'aventure': 'Aventure',
    };
    const enMap = {
      'culture': 'Culture & heritage',
      'nature': 'Nature',
      'gastronomie': 'Food & drink',
      'artisanat': 'Crafts & souks',
      'plage': 'Beach & sea',
      'aventure': 'Adventure',
    };
    return (en ? enMap : fr)[category] ?? category;
  }

  static String interestLabel(String key, bool en) =>
      categoryLabel(key, en);

  /// Options de budget (F02), clés internes stables FR/EN.
  static const List<String> budgets = [
    'economique',
    'intermediaire',
    'confort',
  ];

  static String budgetLabel(String key, bool en) {
    const fr = {
      'economique': 'Économique',
      'intermediaire': 'Modéré',
      'confort': 'Confort',
    };
    const enMap = {
      'economique': 'Budget',
      'intermediaire': 'Mid-range',
      'confort': 'Comfort',
    };
    return (en ? enMap : fr)[key] ?? key;
  }

  static const List<String> stayDurations = ['weekend', 'semaine', 'long'];

  static String stayDurationLabel(String key, bool en) {
    const fr = {
      'weekend': 'Week-end (1-3 jours)',
      'semaine': 'Une semaine (4-7 jours)',
      'long': 'Long séjour (8 jours et +)',
    };
    const enMap = {
      'weekend': 'Weekend (1-3 days)',
      'semaine': 'One week (4-7 days)',
      'long': 'Long stay (8+ days)',
    };
    return (en ? enMap : fr)[key] ?? key;
  }

  static const List<String> rhythms = ['detendu', 'equilibre', 'intense'];

  static String rhythmLabel(String key, bool en) {
    const fr = {
      'detendu': 'Détendu',
      'equilibre': 'Équilibré',
      'intense': 'Intense',
    };
    const enMap = {
      'detendu': 'Relaxed',
      'equilibre': 'Balanced',
      'intense': 'Packed',
    };
    return (en ? enMap : fr)[key] ?? key;
  }

  static String priceLevelLabel(int level, bool en) {
    switch (level) {
      case 0:
        return en ? 'Free' : 'Gratuit';
      case 1:
        return en ? 'Affordable' : 'Abordable';
      case 2:
        return en ? 'Mid-range' : 'Prix modéré';
      default:
        return en ? 'Expensive' : 'Cher';
    }
  }
}
