import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_localizations.dart';
import '../../core/app_theme.dart';
import '../../state/app_state.dart';
import '../../widgets/place_widgets.dart';
import '../place_detail_screen.dart';

/// Favoris de la maquette (F07) : liste des lieux enregistrés,
/// filtre par ville, retrait d'un favori.
class FavoritesTab extends StatefulWidget {
  final VoidCallback onDiscover;

  const FavoritesTab({super.key, required this.onDiscover});

  @override
  State<FavoritesTab> createState() => _FavoritesTabState();
}

class _FavoritesTabState extends State<FavoritesTab> {
  String _cityFilter = 'all';

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final en = context.isEn;
    final favorites = state.favoritePlaces();
    final cities = favorites.map((p) => p.city).toSet().toList()..sort();

    final visible = _cityFilter == 'all'
        ? favorites
        : favorites.where((p) => p.city == _cityFilter).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text('${context.tr('favorites_title')} (${favorites.length})'),
      ),
      body: favorites.isEmpty
          ? EmptyState(
              icon: Icons.favorite_border,
              title: context.tr('favorites_empty_title'),
              subtitle: context.tr('favorites_empty_subtitle'),
              actionLabel: context.tr('favorites_discover'),
              onAction: widget.onDiscover,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Text(
                    context.tr('favorites_filter_city'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(context.tr('favorites_all_cities')),
                          selected: _cityFilter == 'all',
                          onSelected: (_) =>
                              setState(() => _cityFilter = 'all'),
                        ),
                      ),
                      ...cities.map(
                        (city) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(city),
                            selected: _cityFilter == city,
                            onSelected: (_) =>
                                setState(() => _cityFilter = city),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: visible.isEmpty
                      ? EmptyState(
                          icon: Icons.filter_alt_off_outlined,
                          title: context.tr('explore_empty'),
                          subtitle: '',
                        )
                      : ListView.builder(
                          padding:
                              const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          itemCount: visible.length,
                          itemBuilder: (context, index) {
                            final place = visible[index];
                            return PlaceListTile(
                              place: place,
                              en: en,
                              isFavorite: true,
                              onRemove: () =>
                                  state.toggleFavorite(place.id),
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => PlaceDetailScreen(
                                      placeId: place.id,
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}
