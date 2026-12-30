import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_constants.dart';
import '../../core/app_localizations.dart';
import '../../core/app_theme.dart';
import '../../models/place.dart';
import '../../state/app_state.dart';
import '../../widgets/filter_chips.dart';
import '../../widgets/layout.dart';
import '../../widgets/place_widgets.dart';
import '../place_detail_screen.dart';

/// Explorer (F03) : recherche, villes, filtres et liste photo/nom/note.
class ExploreTab extends StatefulWidget {
  const ExploreTab({super.key});

  @override
  State<ExploreTab> createState() => _ExploreTabState();
}

class _ExploreTabState extends State<ExploreTab> {
  late final AppState _state;
  late String _lastHomeCity;
  String? _city;
  String _category = 'all';
  String _priceFilter = 'all';
  String _query = '';
  bool _filtersOpen = false;
  bool _gridView = false;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _state = context.read<AppState>();
    _city = _state.selectedCity;
    _lastHomeCity = _state.selectedCity;
    _state.addListener(_onStateChanged);
  }

  @override
  void dispose() {
    _state.removeListener(_onStateChanged);
    _searchController.dispose();
    super.dispose();
  }

  /// Si la ville choisie sur l'Accueil change, le filtre de l'Explorer suit
  /// (l'onglet reste monté dans l'IndexedStack).
  void _onStateChanged() {
    final next = _state.selectedCity;
    if (next != _lastHomeCity && mounted) {
      _lastHomeCity = next;
      setState(() => _city = next);
    }
  }

  void _reset() {
    setState(() {
      _city = null;
      _category = 'all';
      _priceFilter = 'all';
      _query = '';
      _searchController.clear();
    });
  }

  int get _activeFilterCount =>
      (_category != 'all' ? 1 : 0) + (_priceFilter != 'all' ? 1 : 0);

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final en = context.isEn;
    final wide = MediaQuery.sizeOf(context).width >= 620;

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
    }).toList()..sort((a, b) => b.rating.compareTo(a.rating));

    final countLabel = context.trArgs(
      results.length == 1 ? 'explore_results_one' : 'explore_results_many',
      {'n': '${results.length}'},
    );
    final activeCount = _activeFilterCount;

    void openPlace(Place place) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PlaceDetailScreen(placeId: place.id),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: FrameAppBarTitle(
          context.tr('explore_title'),
          maxWidth: AppTheme.homeMaxWidth,
        ),
      ),
      body: SafeArea(
        top: false,
        child: ContentFrame(
          maxWidth: AppTheme.homeMaxWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _query = v.trim()),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: context.tr('explore_search_hint'),
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: context.tr('clear_search'),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              const SizedBox(height: 12),
              // Villes
              AdaptiveChipBar(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                wrapBreakpoint: 620,
                children: [
                  ChoiceChip(
                    label: Text(context.tr('filter_all_cities')),
                    selected: _city == null,
                    onSelected: (_) => setState(() => _city = null),
                  ),
                  ...AppConstants.cities.map((city) => ChoiceChip(
                        label: Text(city),
                        selected: _city == city,
                        onSelected: (_) =>
                            setState(() => _city = _city == city ? null : city),
                      )),
                ],
              ),
              const SizedBox(height: 12),
              // Filtres repliables pour garder la liste au premier plan
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () =>
                          setState(() => _filtersOpen = !_filtersOpen),
                      icon: Icon(
                        _filtersOpen ? Icons.tune : Icons.tune_outlined,
                        size: 18,
                      ),
                      label: Text(
                        activeCount == 0
                            ? context.tr('filter_category')
                            : '${context.tr('filter_category')} · $activeCount',
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        side: BorderSide(
                          color: activeCount > 0
                              ? AppTheme.accentDark
                              : AppTheme.border,
                        ),
                        foregroundColor: activeCount > 0
                            ? AppTheme.accentDark
                            : AppTheme.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    if (activeCount > 0 || _query.isNotEmpty || _city != null)
                      TextButton(
                        onPressed: _reset,
                        child: Text(context.tr('clear_filters')),
                      ),
                  ],
                ),
              ),
              if (_filtersOpen) ...[
                const SizedBox(height: 12),
                GroupLabel(
                  context.tr('filter_category'),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                const SizedBox(height: 8),
                AdaptiveChipBar(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  wrapBreakpoint: 620,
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
                        onSelected: () =>
                            setState(() => _category = category),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                GroupLabel(
                  context.tr('place_price'),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                const SizedBox(height: 8),
                AdaptiveChipBar(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  wrapBreakpoint: 620,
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
                      onSelected: () =>
                          setState(() => _priceFilter = 'affordable'),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              Expanded(
                child: results.isEmpty
                    ? EmptyState(
                        icon: Icons.search_off_outlined,
                        title: context.tr('explore_empty'),
                        subtitle: context.tr('explore_empty_subtitle'),
                        actionLabel: context.tr('clear_filters'),
                        onAction: _reset,
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(
                                children: [
                                  Text(
                                    countLabel,
                                    style: const TextStyle(
                                      fontFamily: AppTheme.displayFont,
                                      color: AppTheme.textPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const Spacer(),
                                  if (!wide)
                                    IconButton(
                                      tooltip:
                                          context.tr('explore_sort_top_rated'),
                                      onPressed: () =>
                                          setState(() => _gridView = !_gridView),
                                      icon: Icon(
                                        _gridView
                                            ? Icons.view_list_outlined
                                            : Icons.grid_view_rounded,
                                        size: 20,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (_gridView || wide)
                              PlaceCardGrid(
                                places: results,
                                en: en,
                                minCardWidth: wide ? 230 : 160,
                                spacing: 12,
                                isFavorite: state.isFavorite,
                                onToggleFavorite: (id) =>
                                    state.toggleFavorite(id),
                                onTap: openPlace,
                              )
                            else
                              ...results.map(
                                (place) => PlaceListTile(
                                  place: place,
                                  en: en,
                                  isFavorite: state.isFavorite(place.id),
                                  onToggleFavorite: () =>
                                      state.toggleFavorite(place.id),
                                  onTap: () => openPlace(place),
                                ),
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

  Widget _filterChip({
    required String label,
    required bool selected,
    required VoidCallback onSelected,
  }) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
    );
  }
}
