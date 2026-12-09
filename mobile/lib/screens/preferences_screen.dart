import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_constants.dart';
import '../core/app_localizations.dart';
import '../core/app_theme.dart';
import '../models/user_preferences.dart';
import '../state/app_state.dart';

/// Préférences initiales de la maquette (F02) : centres d'intérêt en choix
/// multiples, budget, durée du séjour et rythme, bouton « Continuer ».
/// Réutilisé depuis le Profil (« Modifier les préférences »).
class PreferencesScreen extends StatefulWidget {
  /// Vrai lors du premier parcours (après inscription) : le bouton termine
  /// l'onboarding. Faux en édition depuis le profil.
  final bool isOnboarding;

  const PreferencesScreen({super.key, this.isOnboarding = true});

  @override
  State<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends State<PreferencesScreen> {
  late Set<String> _interests;
  late String _budget;
  late String _stayDuration;
  late String _rhythm;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final prefs = context.read<AppState>().preferences;
    _interests = prefs.interests.toSet();
    _budget = prefs.budget ?? 'intermediaire';
    _stayDuration = prefs.stayDuration ?? 'weekend';
    _rhythm = prefs.rhythm ?? 'equilibre';
  }

  Future<void> _save() async {
    if (_interests.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.trPeek('interests_hint'))),
      );
      return;
    }
    setState(() => _saving = true);
    final current = context.read<AppState>().preferences;
    await context.read<AppState>().savePreferences(
          UserPreferences(
            interests: _interests.toList(),
            budget: _budget,
            stayDuration: _stayDuration,
            rhythm: _rhythm,
            language: current.language,
          ),
          onboardingDone: true,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    if (!widget.isOnboarding) {
      Navigator.of(context).pop();
    }
    // En onboarding, le gate de main.dart bascule sur l'accueil.
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: AppTheme.textPrimary,
        ),
      ),
    );
  }

  Widget _optionGroup({
    required String value,
    required List<String> options,
    required String Function(String) label,
    required ValueChanged<String> onChanged,
  }) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((option) {
        final selected = option == value;
        return ChoiceChip(
          label: Text(label(option)),
          selected: selected,
          onSelected: (_) => setState(() => onChanged(option)),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final en = context.isEn;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('preferences_title')),
        automaticallyImplyLeading: !widget.isOnboarding,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    context.tr('preferences_subtitle'),
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 28),
                  _sectionTitle(context.tr('interests_title')),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: AppConstants.categories.map((category) {
                      final selected = _interests.contains(category);
                      return FilterChip(
                        avatar: Icon(
                          AppConstants.categoryIcon(category),
                          size: 17,
                          color: selected
                              ? Colors.white
                              : AppTheme.textSecondary,
                        ),
                        label: Text(
                          AppConstants.interestLabel(category, en),
                        ),
                        selected: selected,
                        onSelected: (value) {
                          setState(() {
                            if (value) {
                              _interests.add(category);
                            } else {
                              _interests.remove(category);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 28),
                  _sectionTitle(context.tr('budget_title')),
                  _optionGroup(
                    value: _budget,
                    options: AppConstants.budgets,
                    label: (key) => AppConstants.budgetLabel(key, en),
                    onChanged: (v) => _budget = v,
                  ),
                  const SizedBox(height: 28),
                  _sectionTitle(context.tr('duration_title')),
                  _sectionTitle(context.tr('duration_label')),
                  _optionGroup(
                    value: _stayDuration,
                    options: AppConstants.stayDurations,
                    label: (key) => AppConstants.stayDurationLabel(key, en),
                    onChanged: (v) => _stayDuration = v,
                  ),
                  const SizedBox(height: 18),
                  _sectionTitle(context.tr('rhythm_label')),
                  _optionGroup(
                    value: _rhythm,
                    options: AppConstants.rhythms,
                    label: (key) => AppConstants.rhythmLabel(key, en),
                    onChanged: (v) => _rhythm = v,
                  ),
                  const SizedBox(height: 32),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            widget.isOnboarding
                                ? context.tr('continue_button')
                                : context.tr('save_button'),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
