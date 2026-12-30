import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_constants.dart';
import '../../core/app_localizations.dart';
import '../../core/app_theme.dart';
import '../../models/place.dart';
import '../../state/app_state.dart';
import '../../widgets/app_brand.dart';
import '../../widgets/filter_chips.dart';
import '../../widgets/layout.dart';
import '../../widgets/place_widgets.dart';
import '../place_detail_screen.dart';

/// Accueil : une ville en avant, des suggestions utiles, puis les lieux
/// populaires. L'interface laisse la photo respirer et garde les actions claires.
class HomeTab extends StatelessWidget {
  final VoidCallback onGoExplore;

  const HomeTab({super.key, required this.onGoExplore});

  void _openPlace(BuildContext context, String placeId) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PlaceDetailScreen(placeId: placeId)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final en = context.isEn;
    final city = state.selectedCity;
    final suggestions = state.coldStartSuggestions(city: city, limit: 6);
    final popular = state.places.where((p) => p.city == city).toList()
      ..sort((a, b) => b.rating.compareTo(a.rating));

    return Scaffold(
      body: SafeArea(
        child: ContentFrame(
          maxWidth: AppTheme.homeMaxWidth,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
            children: [
              _HomeHeader(state: state, onGoExplore: onGoExplore),
              const SizedBox(height: 24),
              _DestinationHero(
                city: city,
                placesCount: popular.length,
                onExplore: onGoExplore,
                photoPlace: popular.isEmpty ? null : popular.first,
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  Expanded(
                    child: GroupLabel(context.tr('home_choose_city')),
                  ),
                  Text(
                    city,
                    style: const TextStyle(
                      fontFamily: AppTheme.bodyFont,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              AdaptiveChipBar(
                wrapBreakpoint: 560,
                children: AppConstants.cities.map((c) {
                  return ChoiceChip(
                    label: Text(c),
                    selected: c == city,
                    onSelected: (_) => state.setSelectedCity(c),
                  );
                }).toList(),
              ),
              const SizedBox(height: 36),
              SectionTitle(
                title: context.tr('home_suggestions'),
                subtitle: context.tr('home_coldstart_subtitle'),
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth >= 700) {
                    return PlaceCardGrid(
                      places: suggestions,
                      en: en,
                      minCardWidth: 250,
                      spacing: 16,
                      isFavorite: state.isFavorite,
                      onToggleFavorite: (id) => state.toggleFavorite(id),
                      onTap: (place) => _openPlace(context, place.id),
                    );
                  }
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < suggestions.length; i++) ...[
                          if (i > 0) const SizedBox(width: 14),
                          PlaceCard(
                            place: suggestions[i],
                            en: en,
                            width: 260,
                            isFavorite: state.isFavorite(suggestions[i].id),
                            onToggleFavorite: () =>
                                state.toggleFavorite(suggestions[i].id),
                            onTap: () => _openPlace(context, suggestions[i].id),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 40),
              SectionTitle(
                title: context.tr('home_popular'),
                subtitle: city,
                actionLabel: context.tr('see_all'),
                onAction: onGoExplore,
              ),
              const SizedBox(height: 14),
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
        ),
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  final AppState state;
  final VoidCallback onGoExplore;

  const _HomeHeader({required this.state, required this.onGoExplore});

  @override
  Widget build(BuildContext context) {
    final email = state.userEmail ?? '';
    final name = email.contains('@') ? email.split('@').first : email;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 2),
          child: BrandMark(size: 42, framed: false),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('app_title'),
                style: const TextStyle(
                  fontFamily: AppTheme.bodyFont,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondary,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                name.isNotEmpty
                    ? '${context.tr('home_greeting')}, $name'
                    : context.tr('home_greeting'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        IconButton.outlined(
          tooltip: context.tr('nav_explore'),
          onPressed: onGoExplore,
          style: IconButton.styleFrom(
            foregroundColor: AppTheme.textPrimary,
            side: const BorderSide(color: AppTheme.border),
            minimumSize: const Size(48, 48),
            backgroundColor: AppTheme.surface,
          ),
          icon: const Icon(Icons.search, size: 21),
        ),
      ],
    );
  }
}

class _DestinationHero extends StatelessWidget {
  final String city;
  final int placesCount;
  final VoidCallback onExplore;
  final Place? photoPlace;

  const _DestinationHero({
    required this.city,
    required this.placesCount,
    required this.onExplore,
    this.photoPlace,
  });

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 760;
    final countLabel = context.trArgs(
      placesCount == 1 ? 'home_city_count_one' : 'home_city_count_many',
      {'n': '$placesCount'},
    );
    return Container(
      height: wide ? 460 : 360,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        color: AppTheme.ink,
      ),
      child: Stack(
        children: [
          if (photoPlace != null)
            Positioned.fill(
              child: PlacePhoto(
                place: photoPlace!,
                fallback: const SizedBox.shrink(),
              ),
            ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0x14000000),
                    Color(0x4D141A16),
                    Color(0xD9141A16),
                  ],
                  stops: [0.0, 0.45, 1.0],
                ),
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 24,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    countLabel.toUpperCase(),
                    style: const TextStyle(
                      fontFamily: AppTheme.bodyFont,
                      color: Color(0xD9F8F4EE),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    city,
                    style: TextStyle(
                      fontFamily: AppTheme.displayFont,
                      color: Colors.white,
                      fontSize: wide ? 64 : 48,
                      fontWeight: FontWeight.w700,
                      height: 0.96,
                      letterSpacing: -2.0,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    context.tr('app_tagline'),
                    style: const TextStyle(
                      fontFamily: AppTheme.bodyFont,
                      color: Color(0xD6F8F4EE),
                      fontSize: 15,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 22),
                  FilledButton.icon(
                    onPressed: onExplore,
                    icon: const Icon(Icons.arrow_forward, size: 18),
                    label: Text(context.tr('nav_explore')),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.onDark,
                      foregroundColor: AppTheme.ink,
                      minimumSize: const Size(0, 50),
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
