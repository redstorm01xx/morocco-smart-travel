import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_constants.dart';
import '../core/app_localizations.dart';
import '../core/app_theme.dart';
import '../models/place.dart';
import '../state/app_state.dart';
import '../widgets/layout.dart';
import '../widgets/place_widgets.dart';

/// Fiche du lieu (F03/F05/F07/F08) : photographie plein cadre, description,
/// horaires, tarif, adresse, favoris, avis et lieux similaires.
class PlaceDetailScreen extends StatefulWidget {
  final String placeId;

  const PlaceDetailScreen({super.key, required this.placeId});

  @override
  State<PlaceDetailScreen> createState() => _PlaceDetailScreenState();
}

class _PlaceDetailScreenState extends State<PlaceDetailScreen> {
  List<Place> _similar = const [];
  bool _similarLoading = true;
  int _myRating = 5;
  final _commentController = TextEditingController();
  bool _publishing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final state = context.read<AppState>();
      final place = state.placeById(widget.placeId);
      if (place == null) {
        if (mounted) setState(() => _similarLoading = false);
        return;
      }
      final similar = await state.similarPlaces(place);
      if (!mounted) return;
      setState(() {
        _similar = similar;
        _similarLoading = false;
      });
    });
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _publishReview() async {
    setState(() => _publishing = true);
    await context.read<AppState>().addReview(
      placeId: widget.placeId,
      rating: _myRating,
      comment: _commentController.text.trim(),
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

  Widget _factRow({
    required IconData icon,
    required String title,
    required String text,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppTheme.surfaceVariant,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: AppTheme.accentDark),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: AppTheme.bodyFont,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  text,
                  style: const TextStyle(
                    fontFamily: AppTheme.bodyFont,
                    fontSize: 15,
                    color: AppTheme.textPrimary,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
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
          title: context.tr('place_not_found'),
          subtitle: context.tr('error_generic'),
        ),
      );
    }

    final isFavorite = state.isFavorite(place.id);
    final reviews = state.reviewsFor(place.id);
    final heroHeight = MediaQuery.sizeOf(context).width >= 700 ? 400.0 : 310.0;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: heroHeight,
            pinned: true,
            backgroundColor: AppTheme.background,
            leading: IconButton.filled(
              onPressed: () => Navigator.of(context).pop(),
              tooltip: context.tr('back_button'),
              style: IconButton.styleFrom(
                backgroundColor: AppTheme.ink.withValues(alpha: 0.48),
                foregroundColor: Colors.white,
                shape: const CircleBorder(),
              ),
              icon: const Icon(Icons.arrow_back),
            ),
            actions: [
              FavoriteButton(
                isFavorite: isFavorite,
                tooltip: context.tr(
                  isFavorite ? 'remove_from_favorites' : 'add_to_favorites',
                ),
                onPressed: () => state.toggleFavorite(place.id),
              ),
              const SizedBox(width: 10),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: PlaceCover(
                place: place,
                height: heroHeight,
                radius: 0,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: ContentFrame(
              maxWidth: AppTheme.readingMaxWidth,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 36),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      place.name(en),
                      style: Theme.of(context).textTheme.displaySmall,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        RatingStars(
                          rating: place.rating,
                          size: 18,
                          semanticLabel: '${place.rating.toStringAsFixed(1)}/5',
                        ),
                        Text(
                          '${place.rating.toStringAsFixed(1)} · ${place.reviewsCount} ${context.tr('reviews_count_label')}',
                          style: const TextStyle(
                            fontFamily: AppTheme.bodyFont,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${place.city} · ${AppConstants.categoryLabel(place.category, en)} · ${AppConstants.priceLevelLabel(place.priceLevel, en)}',
                      style: const TextStyle(
                        fontFamily: AppTheme.bodyFont,
                        fontSize: 14,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    if (place.imageCredit.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        '${context.tr('photo_credit_prefix')}${place.imageCredit}',
                        style: const TextStyle(
                          fontFamily: AppTheme.bodyFont,
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),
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
                    const SizedBox(height: 30),
                    Text(
                      place.description(en),
                      style: const TextStyle(
                        fontFamily: AppTheme.bodyFont,
                        fontSize: 16,
                        color: AppTheme.textPrimary,
                        height: 1.6,
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Divider(height: 1),
                    _factRow(
                      icon: Icons.schedule_outlined,
                      title: context.tr('place_hours'),
                      text: place.hours(en),
                    ),
                    const Divider(height: 1),
                    _factRow(
                      icon: Icons.payments_outlined,
                      title: context.tr('place_price'),
                      text: place.price(en),
                    ),
                    const Divider(height: 1),
                    _factRow(
                      icon: Icons.location_on_outlined,
                      title: context.tr('place_address'),
                      text: place.address(en),
                    ),
                    const Divider(height: 1),
                    if (place.tags.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: place.tags
                            .map((tag) => Chip(label: Text(tag)))
                            .toList(),
                      ),
                    ],
                    const SizedBox(height: 36),
                    SectionTitle(title: context.tr('reviews_title')),
                    const SizedBox(height: 12),
                    if (reviews.isEmpty)
                      Text(
                        context.tr('reviews_empty'),
                        style: const TextStyle(
                          fontFamily: AppTheme.bodyFont,
                          fontSize: 14,
                          color: AppTheme.textSecondary,
                          height: 1.45,
                        ),
                      )
                    else
                      ...reviews.map((review) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor: AppTheme.surfaceVariant,
                                    child: Text(
                                      review.author.isNotEmpty
                                          ? review.author[0].toUpperCase()
                                          : '?',
                                      style: const TextStyle(
                                        color: AppTheme.accentDark,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      review.author,
                                      style: const TextStyle(
                                        fontFamily: AppTheme.bodyFont,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  RatingStars(
                                    rating: review.rating.toDouble(),
                                    size: 15,
                                    semanticLabel:
                                        '${review.rating.toStringAsFixed(1)}/5',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                review.comment,
                                style: const TextStyle(
                                  fontFamily: AppTheme.bodyFont,
                                  fontSize: 14,
                                  color: AppTheme.textPrimary,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    const SizedBox(height: 10),
                    Card(
                      margin: EdgeInsets.zero,
                      color: AppTheme.surfaceVariant,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              context.tr('review_your_rating'),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: List.generate(5, (index) {
                                final starValue = index + 1;
                                final selected = starValue <= _myRating;
                                return IconButton(
                                  tooltip: context.trArgs(
                                    'review_star_tooltip',
                                    {'n': '$starValue'},
                                  ),
                                  onPressed: () =>
                                      setState(() => _myRating = starValue),
                                  icon: Icon(
                                    selected ? Icons.star : Icons.star_border,
                                    color: AppTheme.accent,
                                    size: 30,
                                  ),
                                );
                              }),
                            ),
                            const SizedBox(height: 4),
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
                    const SizedBox(height: 36),
                    SectionTitle(
                      title: context.tr('similar_places'),
                      subtitle: context.tr('similar_subtitle'),
                    ),
                    const SizedBox(height: 12),
                    if (_similarLoading)
                      const SizedBox(
                        height: 60,
                        child: Center(
                          child: SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      )
                    else if (_similar.isEmpty)
                      Text(
                        context.tr('similar_empty'),
                        style: const TextStyle(
                          fontFamily: AppTheme.bodyFont,
                          fontSize: 13.5,
                          color: AppTheme.textSecondary,
                          height: 1.4,
                        ),
                      )
                    else
                      LayoutBuilder(
                        builder: (context, constraints) {
                          if (constraints.maxWidth >= 620) {
                            return PlaceCardGrid(
                              places: _similar,
                              en: en,
                              isFavorite: state.isFavorite,
                              onToggleFavorite: (id) =>
                                  state.toggleFavorite(id),
                              onTap: (similar) {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        PlaceDetailScreen(placeId: similar.id),
                                  ),
                                );
                              },
                            );
                          }
                          return SizedBox(
                            height: 252,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              clipBehavior: Clip.none,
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
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
