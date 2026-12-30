import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_constants.dart';
import '../../core/app_localizations.dart';
import '../../core/app_theme.dart';
import '../../models/place.dart';
import '../../services/admin_service.dart';
import '../../state/admin_state.dart';
import '../../widgets/layout.dart';
import 'admin_place_form_screen.dart';
import 'admin_widgets.dart';

/// Gestion des lieux (F09) : liste des lieux Supabase, création, édition et
/// suppression. Toutes les opérations passent par l'API d'administration.
class AdminPlacesTab extends StatelessWidget {
  const AdminPlacesTab({super.key});

  Future<void> _openForm(BuildContext context, {Place? place}) async {
    final admin = context.read<AdminState>();
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AdminPlaceFormScreen(state: admin, place: place),
      ),
    );
    if (saved == true && context.mounted) {
      showAdminSnack(context, context.trPeek('admin_saved_place'));
    }
  }

  Future<void> _delete(BuildContext context, Place place) async {
    final admin = context.read<AdminState>();
    final confirmed = await confirmAdminAction(
      context,
      title: context.trPeek('admin_confirm_delete_title'),
      body: context.trArgsPeek('admin_confirm_delete_place_body', {
        'name': place.nameFr,
      }),
      confirmLabel: context.trPeek('admin_delete'),
    );
    if (!confirmed || !context.mounted) return;
    try {
      await admin.deletePlace(place.id);
      if (context.mounted) {
        showAdminSnack(context, context.trPeek('admin_deleted_place'));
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
    final count = admin.places.length;
    final countLabel = context.trArgs(
      count == 1 ? 'admin_places_count_one' : 'admin_places_count_many',
      {'n': '$count'},
    );

    return ContentFrame(
      maxWidth: AppTheme.homeMaxWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: AdminListHeader(
              countLabel: countLabel,
              actionLabel: context.tr('admin_add_place'),
              onAction: () => _openForm(context),
            ),
          ),
          Expanded(child: _buildBody(context, admin, en)),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, AdminState admin, bool en) {
    if (admin.placesLoading && admin.places.isEmpty) {
      return const AdminLoadingView();
    }
    if (admin.placesError != null && admin.places.isEmpty) {
      return AdminErrorView(
        error: admin.placesError,
        onRetry: admin.loadPlaces,
      );
    }
    if (admin.places.isEmpty) {
      return AdminEmptyView(
        icon: Icons.place_outlined,
        title: context.tr('admin_places_empty_title'),
        body: context.tr('admin_places_empty_body'),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (admin.placesError != null)
          AdminInlineError(
            error: admin.placesError!,
            onRetry: admin.loadPlaces,
          ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: admin.places.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final place = admin.places[index];
              return _PlaceCard(
                place: place,
                en: en,
                busy: admin.isBusy('place:${place.id}'),
                onEdit: () => _openForm(context, place: place),
                onDelete: () => _delete(context, place),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _PlaceCard extends StatelessWidget {
  final Place place;
  final bool en;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _PlaceCard({
    required this.place,
    required this.en,
    required this.busy,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final cityColor = AppConstants.cityColor(place.city);
    final showEnName = place.nameEn.isNotEmpty && place.nameEn != place.nameFr;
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
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: cityColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    AppConstants.categoryIcon(place.category),
                    size: 21,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        place.nameFr,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                          height: 1.25,
                        ),
                      ),
                      if (showEnName) ...[
                        const SizedBox(height: 2),
                        Text(
                          place.nameEn,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          AdminBadge(
                            label: place.city,
                            color: cityColor,
                            icon: Icons.place_outlined,
                          ),
                          AdminBadge(
                            label: AppConstants.categoryLabel(
                              place.category,
                              en,
                            ),
                            color: AppTheme.teal,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        place.id,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (place.descriptionFr.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                place.descriptionFr,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.textPrimary,
                  height: 1.4,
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
                  onPressed: busy ? null : onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(context.tr('admin_edit')),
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
