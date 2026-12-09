import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_config.dart';
import '../../core/app_constants.dart';
import '../../core/app_localizations.dart';
import '../../core/app_theme.dart';
import '../../state/app_state.dart';
import '../preferences_screen.dart';

/// Profil de la maquette : modifier les préférences, choisir la langue
/// (FR/EN, exigence §5), se déconnecter.
class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  Future<void> _confirmLogout(BuildContext context) async {
    final state = context.read<AppState>();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.tr('logout_confirm_title')),
        content: Text(dialogContext.tr('logout_confirm_body')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(dialogContext.tr('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(dialogContext.tr('confirm')),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await state.logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final en = context.isEn;
    final prefs = state.preferences;

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('profile_title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: AppTheme.accent.withValues(alpha: 0.2),
                    child: Text(
                      (state.userEmail ?? '?').isNotEmpty
                          ? state.userEmail![0].toUpperCase()
                          : '?',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          state.userEmail ?? '',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          state.isDemoMode
                              ? 'Mode démo local'
                              : 'Supabase Auth',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.verified_user_outlined,
                      color: AppTheme.teal),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Préférences actuelles (résumé)
          if (prefs.interests.isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('interests_title'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: prefs.interests
                          .map(
                            (interest) => Chip(
                              avatar: Icon(
                                AppConstants.categoryIcon(interest),
                                size: 16,
                                color: AppTheme.accent,
                              ),
                              label: Text(
                                AppConstants.interestLabel(interest, en),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 12),
                    if (prefs.budget != null)
                      _infoLine(
                        Icons.payments_outlined,
                        '${context.tr('budget_title')} : ${AppConstants.budgetLabel(prefs.budget!, en)}',
                      ),
                    if (prefs.stayDuration != null)
                      _infoLine(
                        Icons.calendar_month_outlined,
                        '${context.tr('duration_label')} : ${AppConstants.stayDurationLabel(prefs.stayDuration!, en)}',
                      ),
                    if (prefs.rhythm != null)
                      _infoLine(
                        Icons.speed_outlined,
                        '${context.tr('rhythm_label')} : ${AppConstants.rhythmLabel(prefs.rhythm!, en)}',
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          // Modifier les préférences (maquette)
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      const PreferencesScreen(isOnboarding: false),
                ),
              );
            },
            icon: const Icon(Icons.tune_outlined),
            label: Text(context.tr('profile_edit_preferences')),
          ),
          const SizedBox(height: 24),
          // Choisir la langue (maquette)
          Text(
            context.tr('profile_language'),
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'fr', label: Text('Français')),
              ButtonSegment(value: 'en', label: Text('English')),
            ],
            selected: {prefs.language},
            onSelectionChanged: (selection) {
              state.setLanguage(selection.first);
            },
          ),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.lock_outline,
                      size: 18, color: AppTheme.textSecondary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      context.tr('profile_data_note'),
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(
                    state.apiOnline == true
                        ? Icons.cloud_done_outlined
                        : Icons.cloud_off_outlined,
                    size: 18,
                    color: state.apiOnline == true
                        ? AppTheme.teal
                        : AppTheme.textSecondary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${context.tr('profile_api_label')} : ${AppConfig.apiBaseUrl}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 28),
          // Se déconnecter (maquette)
          OutlinedButton.icon(
            onPressed: () => _confirmLogout(context),
            icon: const Icon(Icons.logout, color: AppTheme.danger),
            label: Text(
              context.tr('profile_logout'),
              style: const TextStyle(color: AppTheme.danger),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoLine(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icon, size: 17, color: AppTheme.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
