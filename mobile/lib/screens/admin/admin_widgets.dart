import 'package:flutter/material.dart';

import '../../core/app_localizations.dart';
import '../../core/app_theme.dart';
import '../../services/admin_service.dart';

/// Message lisible et localisé pour une erreur de l'API d'administration.
String adminErrorText(BuildContext context, AdminException error) {
  switch (error.kind) {
    case AdminErrorKind.unauthorized:
      return context.tr('admin_error_session');
    case AdminErrorKind.forbidden:
      return context.tr('admin_error_forbidden');
    case AdminErrorKind.notFound:
      return context.tr('admin_error_not_found');
    case AdminErrorKind.conflict:
      return error.detail ?? context.tr('admin_error_conflict');
    case AdminErrorKind.validation:
      return error.detail ?? context.tr('admin_error_validation');
    case AdminErrorKind.unavailable:
      return error.detail ?? context.tr('admin_error_unavailable');
    case AdminErrorKind.network:
      return context.tr('admin_error_network');
    case AdminErrorKind.generic:
      return error.detail ?? context.tr('admin_error_generic');
  }
}

void showAdminSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// État d'erreur avec bouton « Réessayer ».
class AdminErrorView extends StatelessWidget {
  final AdminException? error;
  final VoidCallback? onRetry;
  final String? title;

  /// Message explicite prioritaire sur le libellé générique de [error]
  /// (ex. corps dédié « espace réservé aux administrateurs »).
  final String? message;

  const AdminErrorView({
    super.key,
    this.error,
    this.onRetry,
    this.title,
    this.message,
  });

  IconData get _icon {
    switch (error?.kind) {
      case AdminErrorKind.unauthorized:
      case AdminErrorKind.forbidden:
        return Icons.lock_outline;
      case AdminErrorKind.network:
      case AdminErrorKind.unavailable:
        return Icons.cloud_off_outlined;
      default:
        return Icons.error_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final resolvedMessage =
        message ??
        (error != null
            ? adminErrorText(context, error!)
            : context.tr('error_generic'));
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppTheme.danger.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(_icon, color: AppTheme.danger, size: 28),
              ),
              const SizedBox(height: 14),
              if (title != null) ...[
                Text(
                  title!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                resolvedMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppTheme.textPrimary,
                  height: 1.45,
                ),
              ),
              if (onRetry != null) ...[
                const SizedBox(height: 18),
                OutlinedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh),
                  label: Text(context.tr('admin_retry')),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Bandeau d'erreur compact affiché au-dessus d'une liste déjà chargée
/// (échec d'actualisation : les données précédentes restent visibles).
class AdminInlineError extends StatelessWidget {
  final AdminException error;
  final VoidCallback? onRetry;

  const AdminInlineError({super.key, required this.error, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
      decoration: BoxDecoration(
        color: AppTheme.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.danger.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, size: 18, color: AppTheme.danger),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              adminErrorText(context, error),
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
                height: 1.35,
              ),
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: Text(context.tr('admin_retry')),
            ),
        ],
      ),
    );
  }
}

/// État vide (aucune donnée ou aucun résultat de filtre).
class AdminEmptyView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;

  const AdminEmptyView({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppTheme.teal.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(icon, color: AppTheme.teal, size: 28),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                body,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: AppTheme.textSecondary,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AdminLoadingView extends StatelessWidget {
  final String? label;

  const AdminLoadingView({super.key, this.label});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              height: 26,
              width: 26,
              child: CircularProgressIndicator(strokeWidth: 2.6),
            ),
            const SizedBox(height: 12),
            Text(
              label ?? context.tr('admin_loading'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Petit badge coloré (statut, langue, ville…).
class AdminBadge extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const AdminBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: AppTheme.textPrimary),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// En-tête de liste : compteur + action principale (ajout).
class AdminListHeader extends StatelessWidget {
  final String countLabel;
  final String? actionLabel;
  final IconData actionIcon;
  final VoidCallback? onAction;

  const AdminListHeader({
    super.key,
    required this.countLabel,
    this.actionLabel,
    this.actionIcon = Icons.add,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          countLabel,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: AppTheme.textSecondary,
          ),
        ),
        if (actionLabel != null)
          FilledButton.icon(
            onPressed: onAction,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            icon: Icon(actionIcon, size: 18),
            label: Text(actionLabel!),
          ),
      ],
    );
  }
}

/// Boîte de dialogue de confirmation (suppression, masquage…).
Future<bool> confirmAdminAction(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
  bool danger = true,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(dialogContext.tr('cancel')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(96, 48),
            backgroundColor: danger ? AppTheme.danger : AppTheme.accentDark,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result == true;
}
