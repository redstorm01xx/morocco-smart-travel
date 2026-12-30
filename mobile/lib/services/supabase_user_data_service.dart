import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/place.dart';
import '../models/review.dart';
import '../models/user_preferences.dart';

/// Accès aux données privées du compte. Chaque requête reste soumise aux
/// policies RLS du schéma Supabase.
class SupabaseUserDataService {
  SupabaseClient get _client => Supabase.instance.client;
  String? get _userId => _client.auth.currentUser?.id;

  Future<List<Place>> loadPlaces() async {
    final rows = await _client.from('places').select().order('name_fr');
    return rows
        .map((row) => Place.fromJson(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<
    ({
      UserPreferences preferences,
      Set<String> favoriteIds,
      List<Review> reviews,
    })?
  >
  load() async {
    final userId = _userId;
    if (userId == null) return null;

    final profile = await _client
        .from('profiles')
        .select('language, interests, budget, stay_duration, rhythm')
        .eq('id', userId)
        .maybeSingle();
    final favorites = await _client
        .from('favorites')
        .select('place_id')
        .eq('user_id', userId);
    final rows = await _client
        .from('reviews')
        .select('id, place_id, rating, comment, created_at')
        .order('created_at', ascending: false);

    final preferences = profile == null
        ? const UserPreferences()
        : UserPreferences.fromJson(Map<String, dynamic>.from(profile));
    return (
      preferences: preferences,
      favoriteIds: favorites.map((row) => row['place_id'] as String).toSet(),
      reviews: rows.map((row) {
        final json = Map<String, dynamic>.from(row);
        return Review.fromJson({...json, 'author': 'Voyageur'});
      }).toList(),
    );
  }

  Future<void> saveProfile(
    UserPreferences preferences, {
    required bool consentGiven,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) return;
    await _client.from('profiles').upsert({
      'id': user.id,
      'email': user.email,
      ...preferences.toJson(),
      'consent_given': consentGiven,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<void> setFavorite(String placeId, bool isFavorite) async {
    final userId = _userId;
    if (userId == null) return;
    if (isFavorite) {
      await _client.from('favorites').upsert({
        'user_id': userId,
        'place_id': placeId,
      }, onConflict: 'user_id,place_id');
    } else {
      await _client
          .from('favorites')
          .delete()
          .eq('user_id', userId)
          .eq('place_id', placeId);
    }
  }

  Future<Review?> addReview({
    required String placeId,
    required int rating,
    required String comment,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    final row = await _client
        .from('reviews')
        .insert({
          'user_id': user.id,
          'place_id': placeId,
          'rating': rating,
          'comment': comment,
        })
        .select('id, place_id, rating, comment, created_at')
        .single();
    return Review.fromJson({...row, 'author': user.email ?? 'Voyageur'});
  }
}
