import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_config.dart';
import '../../core/app_constants.dart';
import '../../core/app_localizations.dart';
import '../../core/app_theme.dart';
import '../../state/app_state.dart';
import '../../widgets/layout.dart';
import '../admin/admin_screen.dart';
import '../preferences_screen.dart';

/// Profil : préférences, langue FR/EN (§5), espace administrateur (F09)
/// et déconnexion.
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
            style: FilledButton.styleFrom(
              minimumSize: const Size(96, 48),
              backgroundColor: AppTheme.danger,
              foregroundColor: Colors.white,
            ),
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
    final email = state.userEmail ?? '';

    return Scaffold(
      appBar: AppBar(
        title: FrameAppBarTitle(
          context.tr('profile_title'),
          maxWidth: AppTheme.formMaxWidth,
        ),
      ),
      body: SafeArea(
        top: false,
        child: ContentFrame(
          maxWidth: AppTheme.formMaxWidth,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: AppTheme.ink,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: AppTheme.accent,
                      child: Text(
                        email.isNotEmpty ? email[0].toUpperCase() : '?',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            email,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: AppTheme.displayFont,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.onDark,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            context.tr(
                              state.isDemoMode
                                  ? 'profile_demo_mode'
                                  : 'profile_supabase_mode',
                            ),
                            style: const TextStyle(
                              fontFamily: AppTheme.bodyFont,
                              fontSize: 12.5,
                              color: AppTheme.onDarkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              Text(
                context.tr('profile_preferences_title'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              if (prefs.interests.isEmpty)
                Text(
                  context.tr('profile_no_interests'),
                  style: const TextStyle(
                    fontFamily: AppTheme.bodyFont,
                    fontSize: 14,
                    color: AppTheme.textSecondary,
                    height: 1.4,
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: prefs.interests
                      .map(
                        (interest) => Chip(
                          label: Text(
                            AppConstants.interestLabel(interest, en),
                          ),
                        ),
                      )
                      .toList(),
                ),
              if (prefs.budget != null ||
                  prefs.stayDuration != null ||
                  prefs.rhythm != null) ...[
                const SizedBox(height: 14),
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
              const SizedBox(height: 16),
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
              // Espace administrateur (F09) : l'entrée n'est proposée qu'aux
              // comptes dont `app_metadata.role == 'admin'`.
              if (state.isAdmin) ...[
                const SizedBox(height: 32),
                const Divider(height: 1),
                const SizedBox(height: 22),
                Text(
                  context.tr('admin_entry_title'),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  context.tr('admin_entry_subtitle'),
                  style: const TextStyle(
                    fontFamily: AppTheme.bodyFont,
                    fontSize: 13.5,
                    color: AppTheme.textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const AdminScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.lock_open_outlined),
                  label: Text(context.tr('admin_entry_button')),
                ),
              ],
              const SizedBox(height: 32),
              const Divider(height: 1),
              const SizedBox(height: 22),
              Text(
                context.tr('profile_language'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 14),
              SegmentedButton<String>(
                expandedInsets: EdgeInsets.zero,
                segments: const [
                  ButtonSegment(value: 'fr', label: Text('Français')),
                  ButtonSegment(value: 'en', label: Text('English')),
                ],
                selected: {prefs.language},
                onSelectionChanged: (selection) {
                  state.setLanguage(selection.first);
                },
              ),
              const SizedBox(height: 26),
              const Divider(height: 1),
              const SizedBox(height: 18),
              _infoLine(Icons.lock_outline, context.tr('profile_data_note')),
              const SizedBox(height: 10),
              _infoLine(
                state.apiOnline == true
                    ? Icons.cloud_done_outlined
                    : Icons.cloud_off_outlined,
                '${context.tr('profile_api_label')} : ${AppConfig.apiBaseUrl}',
              ),
              const SizedBox(height: 28),
              OutlinedButton.icon(
                onPressed: () => _confirmLogout(context),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppTheme.danger),
                ),
                icon: const Icon(Icons.logout, color: AppTheme.danger),
                label: Text(
                  context.tr('profile_logout'),
                  style: const TextStyle(color: AppTheme.danger),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoLine(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 17, color: AppTheme.accentDark),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontFamily: AppTheme.bodyFont,
                fontSize: 13.5,
                color: AppTheme.textPrimary,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
