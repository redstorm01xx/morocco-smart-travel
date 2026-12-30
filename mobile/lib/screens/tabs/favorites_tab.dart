import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_localizations.dart';
import '../../core/app_theme.dart';
import '../../state/app_state.dart';
import '../../widgets/filter_chips.dart';
import '../../widgets/layout.dart';
import '../../widgets/place_widgets.dart';
import '../place_detail_screen.dart';

/// Favoris (F07) : lieux enregistrés, filtre par ville, retrait d'un favori.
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
    final wide = MediaQuery.sizeOf(context).width >= 620;
    final favorites = state.favoritePlaces();
    final cities = favorites.map((p) => p.city).toSet().toList()..sort();

    // Si le filtre de ville n'existe plus (dernier favori de cette ville
    // retiré), on revient automatiquement sur « Toutes ».
    if (_cityFilter != 'all' && !cities.contains(_cityFilter)) {
      _cityFilter = 'all';
    }

    final visible = _cityFilter == 'all'
        ? favorites
        : favorites.where((p) => p.city == _cityFilter).toList();

    void openPlace(String placeId) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PlaceDetailScreen(placeId: placeId),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: FrameAppBarTitle(
          '${context.tr('favorites_title')} (${favorites.length})',
          maxWidth: AppTheme.homeMaxWidth,
        ),
      ),
      body: SafeArea(
        top: false,
        child: ContentFrame(
          maxWidth: AppTheme.homeMaxWidth,
          child: favorites.isEmpty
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
                    AdaptiveChipBar(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                      wrapBreakpoint: 620,
                      children: [
                        ChoiceChip(
                          label: Text(context.tr('favorites_all_cities')),
                          selected: _cityFilter == 'all',
                          onSelected: (_) =>
                              setState(() => _cityFilter = 'all'),
                        ),
                        ...cities.map(
                          (city) => ChoiceChip(
                            label: Text(city),
                            selected: _cityFilter == city,
                            onSelected: (_) =>
                                setState(() => _cityFilter = city),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Expanded(
                      child: visible.isEmpty
                          ? EmptyState(
                              icon: Icons.filter_alt_off_outlined,
                              title: context.tr('favorites_filter_empty_title'),
                              subtitle: context.tr(
                                'favorites_filter_empty_subtitle',
                              ),
                              actionLabel: context.tr('favorites_all_cities'),
                              onAction: () =>
                                  setState(() => _cityFilter = 'all'),
                            )
                          : SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                              child: wide
                                  ? PlaceCardGrid(
                                      places: visible,
                                      en: en,
                                      minCardWidth: 220,
                                      isFavorite: (_) => true,
                                      onToggleFavorite: (id) =>
                                          state.toggleFavorite(id),
                                      onTap: (place) => openPlace(place.id),
                                    )
                                  : Column(
                                      children: [
                                        for (final place in visible)
                                          PlaceListTile(
                                            place: place,
                                            en: en,
                                            isFavorite: true,
                                            onRemove: () =>
                                                state.toggleFavorite(place.id),
                                            onTap: () => openPlace(place.id),
                                          ),
                                      ],
                                    ),
                            ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
