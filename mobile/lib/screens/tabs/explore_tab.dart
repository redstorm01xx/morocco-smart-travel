import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_constants.dart';
import '../../core/app_localizations.dart';
import '../../core/app_theme.dart';
import '../../state/app_state.dart';
import '../../widgets/place_widgets.dart';
import '../place_detail_screen.dart';

/// Explorer de la maquette (F03) : choix parmi les 6 villes, recherche et
/// filtres (catégorie, tarif), liste « photo, nom, note ».
class ExploreTab extends StatefulWidget {
  const ExploreTab({super.key});

  @override
  State<ExploreTab> createState() => _ExploreTabState();
}

class _ExploreTabState extends State<ExploreTab> {
  String? _city;
  String _category = 'all';
  String _priceFilter = 'all';
  String _query = '';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _city = context.read<AppState>().selectedCity;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _reset() {
    setState(() {
      _category = 'all';
      _priceFilter = 'all';
      _query = '';
      _searchController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final en = context.isEn;

    var results = state.places.where((place) {
      if (_city != null && place.city != _city) return false;
      if (_category != 'all' && place.category != _category) return false;
      if (_priceFilter == 'free' && place.priceLevel != 0) return false;
      if (_priceFilter == 'affordable' && place.priceLevel > 1) return false;
      if (_query.isNotEmpty &&
          !place.searchableText().contains(_query.toLowerCase())) {
        return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.rating.compareTo(a.rating));

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('explore_title'))),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              controller: _searchController,
              onChanged: (v) => setState(() => _query = v.trim()),
              decoration: InputDecoration(
                hintText: context.tr('explore_search_hint'),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Choix parmi les 6 villes
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: AppConstants.cities.map((city) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(
                      Icons.location_city_outlined,
                      size: 16,
                      color: _city == city
                          ? Colors.white
                          : AppTheme.textSecondary,
                    ),
                    label: Text(city),
                    selected: _city == city,
                    onSelected: (selected) =>
                        setState(() => _city = selected ? city : null),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          // Filtres : catégorie puis tarif
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _filterChip(
                  label: context.tr('filter_all_categories'),
                  selected: _category == 'all',
                  onSelected: () => setState(() => _category = 'all'),
                ),
                ...AppConstants.categories.map(
                  (category) => _filterChip(
                    label: AppConstants.categoryLabel(category, en),
                    selected: _category == category,
                    onSelected: () => setState(() => _category = category),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _filterChip(
                  label: context.tr('filter_price_all'),
                  selected: _priceFilter == 'all',
                  onSelected: () => setState(() => _priceFilter = 'all'),
                ),
                _filterChip(
                  label: context.tr('filter_free'),
                  selected: _priceFilter == 'free',
                  onSelected: () => setState(() => _priceFilter = 'free'),
                ),
                _filterChip(
                  label: context.tr('filter_affordable'),
                  selected: _priceFilter == 'affordable',
                  onSelected: () => setState(() => _priceFilter = 'affordable'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: results.isEmpty
                ? EmptyState(
                    icon: Icons.search_off_outlined,
                    title: context.tr('explore_empty'),
                    subtitle: '',
                    actionLabel: context.tr('clear_filters'),
                    onAction: _reset,
                  )
                : ListView.builder(
                    padding:
                        const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: results.length,
                    itemBuilder: (context, index) {
                      final place = results[index];
                      return PlaceListTile(
                        place: place,
                        en: en,
                        isFavorite: state.isFavorite(place.id),
                        onToggleFavorite: () =>
                            state.toggleFavorite(place.id),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  PlaceDetailScreen(placeId: place.id),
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

  Widget _filterChip({
    required String label,
    required bool selected,
    required VoidCallback onSelected,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onSelected(),
      ),
    );
  }
}
