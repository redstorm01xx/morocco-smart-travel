import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_constants.dart';
import '../../core/app_localizations.dart';
import '../../core/app_theme.dart';
import '../../state/app_state.dart';
import '../../widgets/place_widgets.dart';
import '../place_detail_screen.dart';

/// Accueil de la maquette : sélecteur de ville, « Suggestions pour vous »
/// (cartes, démarrage à froid F06) et « Lieux populaires » de la ville.
class HomeTab extends StatelessWidget {
  final VoidCallback onGoExplore;

  const HomeTab({super.key, required this.onGoExplore});

  void _openPlace(BuildContext context, String placeId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlaceDetailScreen(placeId: placeId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final en = context.isEn;
    final city = state.selectedCity;

    final suggestions = state.coldStartSuggestions(city: city, limit: 6);
    final popular = state.places
        .where((p) => p.city == city)
        .toList()
      ..sort((a, b) => b.rating.compareTo(a.rating));

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr('home_greeting'),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            Text(
              state.userEmail ?? '',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          // Sélecteur de ville (maquette)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: AppConstants.cities.map((c) {
                final selected = c == city;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(
                      Icons.location_city_outlined,
                      size: 16,
                      color: selected ? Colors.white : AppTheme.textSecondary,
                    ),
                    label: Text(c),
                    selected: selected,
                    onSelected: (_) => state.setSelectedCity(c),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),
          // Statut du backend RAG (transparent pour la démo)
          Row(
            children: [
              Icon(
                state.apiOnline == true
                    ? Icons.cloud_done_outlined
                    : Icons.cloud_off_outlined,
                size: 16,
                color: state.apiOnline == true
                    ? AppTheme.teal
                    : AppTheme.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                context.tr(
                  state.apiOnline == true ? 'backend_online' : 'backend_offline',
                ),
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SectionTitle(
            title: context.tr('home_suggestions'),
            subtitle: context.tr('home_coldstart_subtitle'),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 252,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: suggestions.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final place = suggestions[index];
                return PlaceCard(
                  place: place,
                  en: en,
                  isFavorite: state.isFavorite(place.id),
                  onToggleFavorite: () => state.toggleFavorite(place.id),
                  onTap: () => _openPlace(context, place.id),
                );
              },
            ),
          ),
          const SizedBox(height: 28),
          SectionTitle(
            title: context.tr('home_popular'),
            subtitle: city,
            actionLabel: context.tr('see_all'),
            onAction: onGoExplore,
          ),
          const SizedBox(height: 12),
          ...popular.take(4).map(
                (place) => PlaceListTile(
                  place: place,
                  en: en,
                  isFavorite: state.isFavorite(place.id),
                  onToggleFavorite: () => state.toggleFavorite(place.id),
                  onTap: () => _openPlace(context, place.id),
                ),
              ),
        ],
      ),
    );
  }
}
