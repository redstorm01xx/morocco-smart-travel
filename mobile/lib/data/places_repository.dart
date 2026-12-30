import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/place.dart';

/// Charge le document-source structuré des 6 villes (55 lieux, photos
/// réelles incluses) depuis assets/places.json, copie de data/places.json
/// à la racine du dépôt.
class PlacesRepository {
  static const String assetPath = 'assets/places.json';

  Future<List<Place>> load() async {
    final raw = await rootBundle.loadString(assetPath);
    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];
    return decoded
        .map((e) => Place.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }
}
