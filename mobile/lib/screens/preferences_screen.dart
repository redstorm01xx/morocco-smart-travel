import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_constants.dart';
import '../core/app_localizations.dart';
import '../core/app_theme.dart';
import '../models/user_preferences.dart';
import '../state/app_state.dart';
import '../widgets/layout.dart';

/// Préférences initiales (F02), réutilisées depuis le Profil : centres
/// d'intérêt, budget, durée du séjour et rythme.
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
  bool _showInterestError = false;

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
      setState(() => _showInterestError = true);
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

  Widget _section({
    required String title,
    String? hint,
    required List<Widget> children,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineSmall),
          if (hint != null) ...[
            const SizedBox(height: 6),
            Text(
              hint,
              style: const TextStyle(
                fontFamily: AppTheme.bodyFont,
                fontSize: 13.5,
                color: AppTheme.textSecondary,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 14),
          ...children,
        ],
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
        return ChoiceChip(
          label: Text(label(option)),
          selected: option == value,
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
        title: FrameAppBarTitle(
          context.tr('preferences_title'),
          maxWidth: AppTheme.formMaxWidth,
        ),
        automaticallyImplyLeading: !widget.isOnboarding,
      ),
      body: SafeArea(
        top: false,
        child: ContentFrame(
          maxWidth: AppTheme.formMaxWidth,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              Text(
                context.tr('preferences_subtitle'),
                style: const TextStyle(
                  fontFamily: AppTheme.bodyFont,
                  fontSize: 15,
                  color: AppTheme.textSecondary,
                  height: 1.5,
                ),
              ),
              _section(
                title: context.tr('interests_title'),
                hint: context.tr('interests_hint'),
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: AppConstants.categories.map((category) {
                      final selected = _interests.contains(category);
                      return FilterChip(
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
                            if (_interests.isNotEmpty) {
                              _showInterestError = false;
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  if (_showInterestError) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 17,
                          color: AppTheme.danger,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            context.tr('interests_hint'),
                            style: const TextStyle(
                              fontFamily: AppTheme.bodyFont,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.danger,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
              const Divider(height: 1),
              _section(
                title: context.tr('budget_title'),
                children: [
                  _optionGroup(
                    value: _budget,
                    options: AppConstants.budgets,
                    label: (key) => AppConstants.budgetLabel(key, en),
                    onChanged: (v) => _budget = v,
                  ),
                ],
              ),
              const Divider(height: 1),
              _section(
                title: context.tr('duration_title'),
                children: [
                  GroupLabel(context.tr('duration_label')),
                  const SizedBox(height: 10),
                  _optionGroup(
                    value: _stayDuration,
                    options: AppConstants.stayDurations,
                    label: (key) => AppConstants.stayDurationLabel(key, en),
                    onChanged: (v) => _stayDuration = v,
                  ),
                  const SizedBox(height: 22),
                  GroupLabel(context.tr('rhythm_label')),
                  const SizedBox(height: 10),
                  _optionGroup(
                    value: _rhythm,
                    options: AppConstants.rhythms,
                    label: (key) => AppConstants.rhythmLabel(key, en),
                    onChanged: (v) => _rhythm = v,
                  ),
                ],
              ),
              const SizedBox(height: 12),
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
    );
  }
}
