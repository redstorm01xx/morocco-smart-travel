import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_constants.dart';
import '../../core/app_localizations.dart';
import '../../core/app_theme.dart';
import '../../models/admin_models.dart';
import '../../models/place.dart';
import '../../services/admin_service.dart';
import '../../state/admin_state.dart';
import '../../widgets/layout.dart';
import 'admin_widgets.dart';

/// Gestion des passages du document-source RAG (F09) : liste filtrable par
/// lieu et langue, création, édition du contenu et suppression. Les passages
/// générés automatiquement depuis un lieu sont régénérés côté backend quand
/// le lieu change ; un passage personnalisé ici est conservé.
class AdminChunksTab extends StatelessWidget {
  const AdminChunksTab({super.key});

  Future<void> _openCreateDialog(BuildContext context, AdminState admin) async {
    if (admin.places.isEmpty) {
      showAdminSnack(context, context.trPeek('admin_chunk_no_places'));
      return;
    }
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ChunkDialog(
        state: admin,
        places: admin.places,
        initialPlaceId: admin.chunkPlaceFilter,
        initialLang: admin.chunkLangFilter ?? 'fr',
      ),
    );
    if (saved == true && context.mounted) {
      showAdminSnack(context, context.trPeek('admin_saved_chunk'));
    }
  }

  Future<void> _openEditDialog(
    BuildContext context,
    AdminState admin,
    AdminChunk chunk,
  ) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _ChunkDialog(state: admin, places: admin.places, chunk: chunk),
    );
    if (saved == true && context.mounted) {
      showAdminSnack(context, context.trPeek('admin_saved_chunk'));
    }
  }

  Future<void> _delete(
    BuildContext context,
    AdminState admin,
    AdminChunk chunk,
  ) async {
    final confirmed = await confirmAdminAction(
      context,
      title: context.trPeek('admin_confirm_delete_title'),
      body: context.trPeek('admin_confirm_delete_chunk_body'),
      confirmLabel: context.trPeek('admin_delete'),
    );
    if (!confirmed || !context.mounted) return;
    try {
      await admin.deleteChunk(chunk.id);
      if (context.mounted) {
        showAdminSnack(context, context.trPeek('admin_deleted_chunk'));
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
    final count = admin.chunks.length;
    final countLabel = context.trArgs(
      count == 1 ? 'admin_chunks_count_one' : 'admin_chunks_count_many',
      {'n': '$count'},
    );

    final placeValue = admin.chunkPlaceFilter ?? '';
    final langValue = admin.chunkLangFilter ?? '';

    final placeDropdown = DropdownButtonFormField<String>(
      key: ValueKey('chunk-place-$placeValue'),
      initialValue: placeValue,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: context.tr('admin_chunk_place'),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
      items: [
        DropdownMenuItem(
          value: '',
          child: Text(context.tr('admin_filter_all_places')),
        ),
        for (final place in admin.places)
          DropdownMenuItem(
            value: place.id,
            child: Text(
              place.nameFr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: (value) {
        admin.setChunkFilters(
          placeId: (value == null || value.isEmpty) ? null : value,
          lang: admin.chunkLangFilter,
        );
      },
    );

    final langDropdown = DropdownButtonFormField<String>(
      key: ValueKey('chunk-lang-$langValue'),
      initialValue: langValue,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: context.tr('admin_chunk_language'),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
      items: [
        DropdownMenuItem(
          value: '',
          child: Text(context.tr('admin_filter_all_languages')),
        ),
        DropdownMenuItem(value: 'fr', child: Text(context.tr('admin_lang_fr'))),
        DropdownMenuItem(value: 'en', child: Text(context.tr('admin_lang_en'))),
      ],
      onChanged: (value) {
        admin.setChunkFilters(
          placeId: admin.chunkPlaceFilter,
          lang: (value == null || value.isEmpty) ? null : value,
        );
      },
    );

    return ContentFrame(
      maxWidth: AppTheme.homeMaxWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth >= 540) {
                  return Row(
                    children: [
                      Expanded(child: placeDropdown),
                      const SizedBox(width: 12),
                      Expanded(child: langDropdown),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    placeDropdown,
                    const SizedBox(height: 10),
                    langDropdown,
                  ],
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: AdminListHeader(
              countLabel: countLabel,
              actionLabel: context.tr('admin_add_chunk'),
              onAction: () => _openCreateDialog(context, admin),
            ),
          ),
          Expanded(child: _buildBody(context, admin, en)),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, AdminState admin, bool en) {
    if (admin.chunksLoading && admin.chunks.isEmpty) {
      return const AdminLoadingView();
    }
    if (admin.chunksError != null && admin.chunks.isEmpty) {
      return AdminErrorView(
        error: admin.chunksError,
        onRetry: admin.loadChunks,
      );
    }
    if (admin.chunks.isEmpty) {
      return AdminEmptyView(
        icon: Icons.description_outlined,
        title: context.tr('admin_chunks_empty_title'),
        body: context.tr('admin_chunks_empty_body'),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (admin.chunksError != null)
          AdminInlineError(
            error: admin.chunksError!,
            onRetry: admin.loadChunks,
          ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: admin.chunks.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final chunk = admin.chunks[index];
              return _ChunkCard(
                chunk: chunk,
                en: en,
                busy: admin.isBusy('chunk:${chunk.id}'),
                onEdit: () => _openEditDialog(context, admin, chunk),
                onDelete: () => _delete(context, admin, chunk),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ChunkCard extends StatelessWidget {
  final AdminChunk chunk;
  final bool en;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ChunkCard({
    required this.chunk,
    required this.en,
    required this.busy,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final meta = [
      if (chunk.city.isNotEmpty) chunk.city,
      if (chunk.category.isNotEmpty)
        AppConstants.categoryLabel(chunk.category, en),
    ].join(' · ');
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
                AdminBadge(
                  label: chunk.lang.toUpperCase(),
                  color: chunk.lang == 'en'
                      ? AppTheme.teal
                      : AppTheme.accentDark,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    chunk.placeName(en),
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
              ],
            ),
            if (meta.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                meta,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              chunk.content,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppTheme.textPrimary,
                height: 1.45,
              ),
            ),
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

class _ChunkDialog extends StatefulWidget {
  final AdminState state;
  final List<Place> places;
  final AdminChunk? chunk;
  final String? initialPlaceId;
  final String initialLang;

  const _ChunkDialog({
    required this.state,
    required this.places,
    this.chunk,
    this.initialPlaceId,
    this.initialLang = 'fr',
  });

  @override
  State<_ChunkDialog> createState() => _ChunkDialogState();
}

class _ChunkDialogState extends State<_ChunkDialog> {
  late final TextEditingController _content;
  String? _placeId;
  late String _lang;
  String? _error;
  bool _saving = false;

  bool get _isNew => widget.chunk == null;

  @override
  void initState() {
    super.initState();
    _content = TextEditingController(text: widget.chunk?.content ?? '');
    _lang = widget.chunk?.lang ?? widget.initialLang;
    if (_lang != 'fr' && _lang != 'en') _lang = 'fr';
    if (!_isNew) {
      _placeId = widget.chunk!.placeId;
    } else if (widget.initialPlaceId != null &&
        widget.places.any((p) => p.id == widget.initialPlaceId)) {
      _placeId = widget.initialPlaceId;
    } else if (widget.places.isNotEmpty) {
      _placeId = widget.places.first.id;
    }
  }

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final content = _content.text.trim();
    String? validation;
    if (_placeId == null || _placeId!.isEmpty) {
      validation = context.trPeek('admin_chunk_place_required');
    } else if (content.length < 10) {
      validation = context.trPeek('admin_chunk_too_short');
    }
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_isNew) {
        await widget.state.createChunk(
          placeId: _placeId!,
          lang: _lang,
          content: content,
        );
      } else {
        await widget.state.updateChunk(widget.chunk!.id, content);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on AdminException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = adminErrorText(context, e);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = context.trPeek('error_generic');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return AlertDialog(
      title: Text(context.tr(_isNew ? 'admin_add_chunk' : 'admin_edit_chunk')),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_isNew) ...[
                DropdownButtonFormField<String>(
                  initialValue: _placeId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: context.tr('admin_chunk_place'),
                  ),
                  items: [
                    for (final place in widget.places)
                      DropdownMenuItem(
                        value: place.id,
                        child: Text(
                          place.nameFr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: _saving
                      ? null
                      : (value) => setState(() => _placeId = value),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _lang,
                  decoration: InputDecoration(
                    labelText: context.tr('admin_chunk_language'),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'fr',
                      child: Text(context.tr('admin_lang_fr')),
                    ),
                    DropdownMenuItem(
                      value: 'en',
                      child: Text(context.tr('admin_lang_en')),
                    ),
                  ],
                  onChanged: _saving
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() => _lang = value);
                          }
                        },
                ),
                const SizedBox(height: 12),
              ] else ...[
                Text(
                  '${widget.chunk!.placeName(context.isEn)} · '
                  '${widget.chunk!.lang.toUpperCase()}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _content,
                enabled: !_saving,
                minLines: 5,
                maxLines: 12,
                decoration: InputDecoration(
                  labelText: context.tr('admin_chunk_content'),
                  hintText: context.tr('admin_chunk_content_hint'),
                  alignLabelWithHint: true,
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.danger.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.danger.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        size: 18,
                        color: AppTheme.danger,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          error,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: Text(context.tr('cancel')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(96, 48),
            backgroundColor: AppTheme.accentDark,
            foregroundColor: Colors.white,
          ),
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(context.tr('save_button')),
        ),
      ],
    );
  }
}
