import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_localizations.dart';
import '../../core/app_theme.dart';
import '../../models/admin_models.dart';
import '../../services/admin_service.dart';
import '../../state/admin_state.dart';
import '../../widgets/layout.dart';
import 'admin_widgets.dart';

/// Modération des avis (F09) : liste des avis Supabase avec filtre
/// visible/masqué, masquage (exclu de la lecture publique), rétablissement
/// et suppression définitive. Chaque action est confirmée et journalisée
/// côté serveur (`moderated_by`, `moderated_at`).
class AdminReviewsTab extends StatefulWidget {
  const AdminReviewsTab({super.key});

  @override
  State<AdminReviewsTab> createState() => _AdminReviewsTabState();
}

class _AdminReviewsTabState extends State<AdminReviewsTab> {
  String _filter = 'all';

  static String? _formatDate(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final dt = DateTime.tryParse(raw);
    if (dt == null) return raw;
    final local = dt.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)}';
  }

  Future<void> _toggleStatus(
    BuildContext context,
    AdminState admin,
    AdminReview review,
  ) async {
    final hiding = !review.isHidden;
    if (hiding) {
      final confirmed = await confirmAdminAction(
        context,
        title: context.trPeek('admin_confirm_hide_title'),
        body: context.trPeek('admin_confirm_hide_review_body'),
        confirmLabel: context.trPeek('admin_hide'),
      );
      if (!confirmed || !context.mounted) return;
    }
    try {
      await admin.moderateReview(review.id, hiding ? 'hidden' : 'visible');
      if (context.mounted) {
        showAdminSnack(
          context,
          context.trPeek(
            hiding ? 'admin_review_hidden' : 'admin_review_visible',
          ),
        );
      }
    } on AdminException catch (e) {
      if (context.mounted) {
        showAdminSnack(context, adminErrorText(context, e));
      }
    }
  }

  Future<void> _delete(
    BuildContext context,
    AdminState admin,
    AdminReview review,
  ) async {
    final confirmed = await confirmAdminAction(
      context,
      title: context.trPeek('admin_confirm_delete_title'),
      body: context.trPeek('admin_confirm_delete_review_body'),
      confirmLabel: context.trPeek('admin_delete'),
    );
    if (!confirmed || !context.mounted) return;
    try {
      await admin.deleteReview(review.id);
      if (context.mounted) {
        showAdminSnack(context, context.trPeek('admin_review_deleted'));
      }
    } on AdminException catch (e) {
      if (context.mounted) {
        showAdminSnack(context, adminErrorText(context, e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminState>();
    final en = context.isEn;
    final total = admin.reviews.length;
    final filtered = admin.reviews.where((review) {
      if (_filter == 'visible') return !review.isHidden;
      if (_filter == 'hidden') return review.isHidden;
      return true;
    }).toList();
    final countLabel = context.trArgs(
      total == 1 ? 'admin_reviews_count_one' : 'admin_reviews_count_many',
      {'n': '$total'},
    );

    return ContentFrame(
      maxWidth: AppTheme.homeMaxWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: Text(context.tr('admin_reviews_filter_all')),
                  selected: _filter == 'all',
                  onSelected: (_) => setState(() => _filter = 'all'),
                ),
                ChoiceChip(
                  label: Text(context.tr('admin_reviews_filter_visible')),
                  selected: _filter == 'visible',
                  onSelected: (_) => setState(() => _filter = 'visible'),
                ),
                ChoiceChip(
                  label: Text(context.tr('admin_reviews_filter_hidden')),
                  selected: _filter == 'hidden',
                  onSelected: (_) => setState(() => _filter = 'hidden'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Text(
              countLabel,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
          Expanded(child: _buildBody(context, admin, en, filtered)),
        ],
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AdminState admin,
    bool en,
    List<AdminReview> filtered,
  ) {
    if (admin.reviewsLoading && admin.reviews.isEmpty) {
      return const AdminLoadingView();
    }
    if (admin.reviewsError != null && admin.reviews.isEmpty) {
      return AdminErrorView(
        error: admin.reviewsError,
        onRetry: admin.loadReviews,
      );
    }
    if (admin.reviews.isEmpty) {
      return AdminEmptyView(
        icon: Icons.rate_review_outlined,
        title: context.tr('admin_reviews_empty_title'),
        body: context.tr('admin_reviews_empty_body'),
      );
    }
    if (filtered.isEmpty) {
      return AdminEmptyView(
        icon: Icons.filter_alt_outlined,
        title: context.tr('admin_reviews_empty_title'),
        body: context.tr('admin_reviews_filter_empty'),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (admin.reviewsError != null)
          AdminInlineError(
            error: admin.reviewsError!,
            onRetry: admin.loadReviews,
          ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: filtered.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final review = filtered[index];
              return _ReviewCard(
                review: review,
                en: en,
                busy: admin.isBusy('review:${review.id}'),
                onToggle: () => _toggleStatus(context, admin, review),
                onDelete: () => _delete(context, admin, review),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ReviewCard extends StatelessWidget {
  final AdminReview review;
  final bool en;
  final bool busy;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  const _ReviewCard({
    required this.review,
    required this.en,
    required this.busy,
    required this.onToggle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final date = _AdminReviewsTabState._formatDate(review.createdAt);
    final author = (review.authorEmail ?? '').trim().isEmpty
        ? context.tr('admin_review_author_unknown')
        : review.authorEmail!.trim();
    final rating = review.rating.clamp(0, 5);
    final statusColor = review.isHidden ? AppTheme.danger : AppTheme.teal;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    review.placeName(en),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                      height: 1.25,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                AdminBadge(
                  label: context.tr(
                    review.isHidden
                        ? 'admin_review_status_hidden'
                        : 'admin_review_status_visible',
                  ),
                  color: statusColor,
                  icon: review.isHidden
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
              ],
            ),
            const SizedBox(height: 7),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < 5; i++)
                      Icon(
                        i < rating
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 16,
                        color: i < rating
                            ? AppTheme.accent
                            : AppTheme.textSecondary,
                      ),
                    const SizedBox(width: 4),
                    Text(
                      '$rating/5',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
                Text(
                  author,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (date != null)
                  Text(
                    date,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
              ],
            ),
            if (review.comment.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                review.comment,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: AppTheme.textPrimary,
                  height: 1.45,
                ),
              ),
            ],
            const SizedBox(height: 6),
            Wrap(
              spacing: 4,
              runSpacing: 0,
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (busy)
                  const Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                TextButton.icon(
                  onPressed: busy ? null : onToggle,
                  icon: Icon(
                    review.isHidden
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 18,
                  ),
                  label: Text(
                    context.tr(
                      review.isHidden ? 'admin_restore' : 'admin_hide',
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: busy ? null : onDelete,
                  style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: Text(context.tr('admin_delete')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
