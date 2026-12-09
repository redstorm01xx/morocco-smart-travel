import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_constants.dart';
import '../core/app_localizations.dart';
import '../core/app_theme.dart';
import '../models/place.dart';
import '../state/app_state.dart';
import '../widgets/place_widgets.dart';

/// Fiche du lieu de la maquette (F03/F05/F07/F08) : photos, description,
/// horaires, tarif, « Ajouter aux favoris », avis (lire et publier),
/// lieux similaires cliquables.
class PlaceDetailScreen extends StatefulWidget {
  final String placeId;

  const PlaceDetailScreen({super.key, required this.placeId});

  @override
  State<PlaceDetailScreen> createState() => _PlaceDetailScreenState();
}

class _PlaceDetailScreenState extends State<PlaceDetailScreen> {
  List<Place> _similar = const [];
  int _myRating = 5;
  final _commentController = TextEditingController();
  bool _publishing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final state = context.read<AppState>();
      final place = state.placeById(widget.placeId);
      if (place == null) return;
      final similar = await state.similarPlaces(place);
      if (!mounted) return;
      setState(() => _similar = similar);
    });
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _publishReview() async {
    final comment = _commentController.text.trim();
    setState(() => _publishing = true);
    await context.read<AppState>().addReview(
          placeId: widget.placeId,
          rating: _myRating,
          comment: comment,
        );
    if (!mounted) return;
    setState(() {
      _publishing = false;
      _commentController.clear();
      _myRating = 5;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.trPeek('review_published_snackbar'))),
    );
  }

  Widget _infoCard({
    required IconData icon,
    required String title,
    required String text,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppTheme.accent, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    text,
                    style: const TextStyle(
                      fontSize: 14.5,
                      color: AppTheme.textPrimary,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final en = context.isEn;
    final place = state.placeById(widget.placeId);

    if (place == null) {
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          icon: Icons.place_outlined,
          title: context.tr('error_generic'),
          subtitle: '',
        ),
      );
    }

    final isFavorite = state.isFavorite(place.id);
    final reviews = state.reviewsFor(place.id);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 250,
            pinned: true,
            backgroundColor: AppTheme.background,
            leading: IconButton.filled(
              onPressed: () => Navigator.of(context).pop(),
              style: IconButton.styleFrom(
                backgroundColor: Colors.black.withValues(alpha: 0.45),
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.arrow_back),
            ),
            actions: [
              FavoriteButton(
                isFavorite: isFavorite,
                onPressed: () => state.toggleFavorite(place.id),
              ),
              const SizedBox(width: 8),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  PlaceCover(place: place, height: 250, radius: 0),
                  // Mini-galerie (photos) : variantes du même visuel.
                  Positioned(
                    left: 16,
                    bottom: 14,
                    child: Row(
                      children: List.generate(3, (index) {
                        return Padding(
                          padding: EdgeInsets.only(right: index == 2 ? 0 : 8),
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: index == 0
                                    ? Colors.white
                                    : Colors.white.withValues(alpha: 0.35),
                                width: index == 0 ? 2 : 1,
                              ),
                              color: AppConstants.cityColor(place.city)
                                  .withValues(alpha: 0.45 + index * 0.15),
                            ),
                            child: Icon(
                              AppConstants.categoryIcon(place.category),
                              color: Colors.white.withValues(alpha: 0.9),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    place.name(en),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      RatingStars(rating: place.rating, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        '${place.rating.toStringAsFixed(1)} · ${place.reviewsCount} ${context.tr('reviews_count_label')}',
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Chip(
                        avatar: const Icon(Icons.location_on_outlined,
                            size: 16, color: AppTheme.accent),
                        label: Text(place.city),
                      ),
                      Chip(
                        avatar: Icon(
                          AppConstants.categoryIcon(place.category),
                          size: 16,
                          color: AppTheme.accent,
                        ),
                        label: Text(
                          AppConstants.categoryLabel(place.category, en),
                        ),
                      ),
                      Chip(
                        avatar: const Icon(Icons.payments_outlined,
                            size: 16, color: AppTheme.accent),
                        label: Text(
                          AppConstants.priceLevelLabel(place.priceLevel, en),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: () => state.toggleFavorite(place.id),
                    icon: Icon(
                      isFavorite ? Icons.favorite : Icons.favorite_border,
                    ),
                    label: Text(
                      context.tr(
                        isFavorite
                            ? 'remove_from_favorites'
                            : 'add_to_favorites',
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  SectionTitle(title: context.tr('place_description')),
                  const SizedBox(height: 8),
                  Text(
                    place.description(en),
                    style: const TextStyle(
                      fontSize: 15,
                      color: AppTheme.textPrimary,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _infoCard(
                    icon: Icons.schedule_outlined,
                    title: context.tr('place_hours'),
                    text: place.hours(en),
                  ),
                  _infoCard(
                    icon: Icons.payments_outlined,
                    title: context.tr('place_price'),
                    text: place.price(en),
                  ),
                  _infoCard(
                    icon: Icons.location_on_outlined,
                    title: context.tr('place_address'),
                    text: place.address(en),
                  ),
                  if (place.tags.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: place.tags
                          .map((tag) => Chip(label: Text(tag)))
                          .toList(),
                    ),
                  ],
                  const SizedBox(height: 28),
                  // Avis : lire et publier (F08)
                  SectionTitle(title: context.tr('reviews_title')),
                  const SizedBox(height: 12),
                  if (reviews.isEmpty)
                    Text(
                      context.tr('reviews_empty'),
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppTheme.textSecondary,
                      ),
                    )
                  else
                    ...reviews.map((review) {
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor:
                                        AppTheme.surfaceVariant,
                                    child: Text(
                                      review.author.isNotEmpty
                                          ? review.author[0].toUpperCase()
                                          : '?',
                                      style: const TextStyle(
                                        color: AppTheme.accent,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      review.author,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                  ),
                                  RatingStars(
                                    rating: review.rating.toDouble(),
                                    size: 15,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                review.comment,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: AppTheme.textPrimary,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            context.tr('review_your_rating'),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: List.generate(5, (index) {
                              final starValue = index + 1;
                              return IconButton(
                                onPressed: () =>
                                    setState(() => _myRating = starValue),
                                icon: Icon(
                                  starValue <= _myRating
                                      ? Icons.star
                                      : Icons.star_border,
                                  color: AppTheme.accent,
                                  size: 30,
                                ),
                              );
                            }),
                          ),
                          TextField(
                            controller: _commentController,
                            minLines: 2,
                            maxLines: 4,
                            decoration: InputDecoration(
                              hintText: context.tr('review_comment_hint'),
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _publishing ? null : _publishReview,
                            child: _publishing
                                ? const SizedBox(
                                    height: 18,
                                    width: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(context.tr('review_publish')),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  // Lieux similaires (F05)
                  SectionTitle(
                    title: context.tr('similar_places'),
                    subtitle: context.tr('similar_subtitle'),
                  ),
                  const SizedBox(height: 12),
                  if (_similar.isEmpty)
                    const SizedBox(
                      height: 60,
                      child: Center(
                        child: SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppTheme.accent,
                          ),
                        ),
                      ),
                    )
                  else
                    SizedBox(
                      height: 228,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _similar.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final similar = _similar[index];
                          return PlaceCard(
                            place: similar,
                            en: en,
                            isFavorite: state.isFavorite(similar.id),
                            onToggleFavorite: () =>
                                state.toggleFavorite(similar.id),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => PlaceDetailScreen(
                                    placeId: similar.id,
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
            ),
          ),
        ],
      ),
    );
  }
}
