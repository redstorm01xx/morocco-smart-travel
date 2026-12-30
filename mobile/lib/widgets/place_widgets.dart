import 'package:flutter/material.dart';

import '../core/app_constants.dart';
import '../core/app_localizations.dart';
import '../core/app_theme.dart';
import '../models/place.dart';

/// Photo réelle propre au lieu : copie locale embarquée en priorité
/// (hors-ligne), puis URL distante, puis [fallback] si aucune n'est
/// disponible ou si le chargement échoue.
class PlacePhoto extends StatelessWidget {
  final Place place;
  final Widget fallback;
  final double? width;
  final double? height;
  final BoxFit fit;

  const PlacePhoto({
    super.key,
    required this.place,
    required this.fallback,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    if (!place.hasPhoto) return fallback;
    return SizedBox(
      width: width,
      height: height,
      child: Image.asset(
        place.imageAsset,
        fit: fit,
        width: width,
        height: height,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => Image.network(
          place.imageUrl,
          fit: fit,
          width: width,
          height: height,
          loadingBuilder: (_, child, progress) =>
              progress == null ? child : fallback,
          errorBuilder: (_, _, _) => fallback,
        ),
      ),
    );
  }
}

/// Couverture d'un lieu : sa photo réelle plein cadre, avec le dégradé
/// aux couleurs de la ville en repli (chargement ou photo indisponible).
class PlaceCover extends StatelessWidget {
  final Place place;
  final double height;
  final double? width;
  final double radius;
  final bool showCityBadge;

  const PlaceCover({
    super.key,
    required this.place,
    this.height = 120,
    this.width,
    this.radius = 16,
    this.showCityBadge = true,
  });

  @override
  Widget build(BuildContext context) {
    final color = AppConstants.cityColor(place.city);
    final darker = Color.lerp(color, AppTheme.ink, 0.45) ?? color;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        height: height,
        width: width,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [color, darker],
                ),
              ),
            ),
            if (place.hasPhoto)
              PlacePhoto(place: place, fallback: const SizedBox.shrink()),
          ],
        ),
      ),
    );
  }
}

/// Étoiles de notation (note sur 5).
class RatingStars extends StatelessWidget {
  final double rating;
  final double size;
  final String? semanticLabel;

  const RatingStars({
    super.key,
    required this.rating,
    this.size = 16,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final stars = Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        final fill = rating - index;
        IconData icon;
        if (fill >= 0.75) {
          icon = Icons.star;
        } else if (fill >= 0.25) {
          icon = Icons.star_half;
        } else {
          icon = Icons.star_border;
        }
        return Icon(icon, size: size, color: AppTheme.accent);
      }),
    );
    if (semanticLabel == null) return stars;
    return Semantics(
      label: semanticLabel,
      child: ExcludeSemantics(child: stars),
    );
  }
}

/// Note compacte « ★ 4,8 » utilisée dans les listes et cartes.
class RatingBadge extends StatelessWidget {
  final double rating;

  const RatingBadge({super.key, required this.rating});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star_rounded, size: 16, color: AppTheme.accent),
        const SizedBox(width: 4),
        Text(
          rating.toStringAsFixed(1),
          style: const TextStyle(
            fontFamily: AppTheme.bodyFont,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }
}

/// Titre de section avec action optionnelle.
class SectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback? onAction;
  final String? actionLabel;

  const SectionTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.onAction,
    this.actionLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.headlineSmall),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    fontFamily: AppTheme.bodyFont,
                    fontSize: 13.5,
                    color: AppTheme.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (onAction != null && actionLabel != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}

/// Bouton favori superposé à une photo. Cible tactile de 44 px.
class FavoriteButton extends StatelessWidget {
  final bool isFavorite;
  final VoidCallback onPressed;
  final String? tooltip;

  const FavoriteButton({
    super.key,
    required this.isFavorite,
    required this.onPressed,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton.filled(
      onPressed: onPressed,
      tooltip: tooltip,
      style: IconButton.styleFrom(
        backgroundColor: AppTheme.ink.withValues(alpha: 0.48),
        foregroundColor: Colors.white,
        minimumSize: const Size(42, 42),
        maximumSize: const Size(42, 42),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
      icon: Icon(
        isFavorite ? Icons.favorite : Icons.favorite_border,
        size: 20,
        color: isFavorite ? AppTheme.accent : Colors.white,
      ),
    );
  }
}

/// Carte photo-dominante (suggestions, similaires).
/// [width] à null laisse la carte occuper la largeur disponible (grille).
class PlaceCard extends StatelessWidget {
  final Place place;
  final bool en;
  final VoidCallback onTap;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;
  final double? width;

  const PlaceCard({
    super.key,
    required this.place,
    required this.en,
    required this.onTap,
    this.isFavorite = false,
    this.onToggleFavorite,
    this.width = 260,
  });

  @override
  Widget build(BuildContext context) {
    final card = Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              children: [
                PlaceCover(
                  place: place,
                  height: 184,
                  width: double.infinity,
                  radius: 0,
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          AppTheme.ink.withValues(alpha: 0.08),
                        ],
                      ),
                    ),
                  ),
                ),
                if (onToggleFavorite != null)
                  Positioned(
                    right: 12,
                    top: 12,
                    child: FavoriteButton(
                      isFavorite: isFavorite,
                      tooltip: context.trPeek(
                        isFavorite
                            ? 'remove_from_favorites'
                            : 'add_to_favorites',
                      ),
                      onPressed: onToggleFavorite!,
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${place.city} · ${AppConstants.categoryLabel(place.category, en)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: AppTheme.bodyFont,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textSecondary,
                      letterSpacing: 0.1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    place.name(en),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontSize: 17,
                          height: 1.25,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      RatingBadge(rating: place.rating),
                      const Spacer(),
                      Text(
                        AppConstants.priceLevelLabel(place.priceLevel, en),
                        style: const TextStyle(
                          fontFamily: AppTheme.bodyFont,
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (width == null) return card;
    return SizedBox(width: width, child: card);
  }
}

/// Grille responsive de cartes (suggestions et lieux similaires sur les
/// écrans larges).
class PlaceCardGrid extends StatelessWidget {
  final List<Place> places;
  final bool en;
  final bool Function(String placeId) isFavorite;
  final void Function(String placeId) onToggleFavorite;
  final void Function(Place place) onTap;
  final double minCardWidth;
  final double spacing;

  const PlaceCardGrid({
    super.key,
    required this.places,
    required this.en,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onTap,
    this.minCardWidth = 230,
    this.spacing = 14,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = (constraints.maxWidth / minCardWidth).floor().clamp(
          2,
          4,
        );
        final cardWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final place in places)
              SizedBox(
                width: cardWidth,
                child: PlaceCard(
                  place: place,
                  en: en,
                  width: null,
                  isFavorite: isFavorite(place.id),
                  onToggleFavorite: () => onToggleFavorite(place.id),
                  onTap: () => onTap(place),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Ligne éditoriale « photo, nom, note » (Explorer, Favoris, populaires).
class PlaceListTile extends StatelessWidget {
  final Place place;
  final bool en;
  final VoidCallback onTap;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onRemove;

  const PlaceListTile({
    super.key,
    required this.place,
    required this.en,
    required this.onTap,
    this.isFavorite = false,
    this.onToggleFavorite,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 360;
        final imageWidth = compact ? 96.0 : 122.0;
        final imageHeight = compact ? 118.0 : 132.0;
        final removeButton = onRemove != null;
        final hasFavoriteAction = removeButton || onToggleFavorite != null;
        final favoriteActive = removeButton || isFavorite;

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(22),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: PlaceCover(
                      place: place,
                      height: imageHeight,
                      width: imageWidth,
                      radius: 16,
                      showCityBadge: false,
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        6,
                        14,
                        hasFavoriteAction ? 2 : 16,
                        14,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            place.name(en),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontSize: 17, height: 1.25),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${place.city} · ${AppConstants.categoryLabel(place.category, en)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: AppTheme.bodyFont,
                              fontSize: 12.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              RatingBadge(rating: place.rating),
                              const SizedBox(width: 12),
                              Flexible(
                                child: Text(
                                  AppConstants.priceLevelLabel(
                                    place.priceLevel,
                                    en,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: AppTheme.bodyFont,
                                    fontSize: 12.5,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (hasFavoriteAction)
                    Align(
                      alignment: Alignment.center,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: IconButton(
                          onPressed: removeButton ? onRemove : onToggleFavorite,
                          tooltip: context.trPeek(
                            removeButton
                                ? 'remove_favorite'
                                : (isFavorite
                                      ? 'remove_from_favorites'
                                      : 'add_to_favorites'),
                          ),
                          icon: Icon(
                            favoriteActive
                                ? Icons.favorite
                                : Icons.favorite_border,
                            color: favoriteActive
                                ? AppTheme.accent
                                : AppTheme.textSecondary,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// État vide explicite (favoris vides, aucun résultat).
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppTheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Icon(icon, size: 30, color: AppTheme.accentDark),
              ),
              const SizedBox(height: 22),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (subtitle.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: AppTheme.bodyFont,
                    fontSize: 14.5,
                    color: AppTheme.textSecondary,
                    height: 1.6,
                  ),
                ),
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: onAction,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                  ),
                  child: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
