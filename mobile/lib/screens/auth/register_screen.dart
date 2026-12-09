import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_localizations.dart';
import '../../core/app_theme.dart';
import '../../services/auth_service.dart';
import '../../state/app_state.dart';
import 'widgets/auth_widgets.dart';

/// Écran Inscription de la maquette : e-mail, mot de passe et confirmation,
/// « Créer le compte », lien « déjà inscrit » (F01).
/// Le consentement loi 09-08 est exigé avant la création du compte (§5).
class RegisterScreen extends StatefulWidget {
  /// Mode intégré dans l'écran Connexion (bascule interne plutôt que
  /// Navigator.push) : garantit que le gate d'authentification reprend
  /// la main proprement dès la session créée.
  final bool embedded;
  final VoidCallback? onSwitchToLogin;

  const RegisterScreen({super.key, this.embedded = false, this.onSwitchToLogin});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _loading = false;
  bool _obscure = true;
  bool _consent = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_consent) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.trPeek('consent_required'))),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      final result = await context.read<AppState>().register(
            _emailController.text,
            _passwordController.text,
            _consent,
          );
      if (!mounted) return;
      if (!result.sessionCreated) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.trPeek('error_generic')),
          ),
        );
        return;
      }
      // Session créée : le gate (main.dart) bascule sur les préférences
      // initiales. En mode autonome, on dépile cet écran ; en mode intégré,
      // le gate remplace directement tout l'écran d'authentification.
      if (!widget.embedded) Navigator.of(context).pop();
    } on AuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(authErrorMessage(context, e.code))),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.trPeek('error_generic'))),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      context.tr('register_title'),
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      context.tr('register_subtitle'),
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 24),
                    EmailField(controller: _emailController),
                    const SizedBox(height: 16),
                    PasswordField(
                      controller: _passwordController,
                      label: context.tr('password_label'),
                      hint: context.tr('password_hint'),
                      obscure: _obscure,
                      onToggleObscure: () =>
                          setState(() => _obscure = !_obscure),
                    ),
                    const SizedBox(height: 16),
                    PasswordField(
                      controller: _confirmController,
                      label: context.tr('password_confirm_label'),
                      hint: context.tr('password_confirm_label'),
                      obscure: _obscure,
                      onToggleObscure: () =>
                          setState(() => _obscure = !_obscure),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return context.trPeek('error_password_short');
                        }
                        if (value != _passwordController.text) {
                          return context.trPeek('error_password_mismatch');
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Checkbox(
                              value: _consent,
                              onChanged: (v) =>
                                  setState(() => _consent = v ?? false),
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(
                                  context.tr('consent_text'),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.textSecondary,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _loading ? null : _submit,
                      child: _loading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(context.tr('register_button_title')),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () {
                        if (widget.embedded) {
                          widget.onSwitchToLogin?.call();
                        } else {
                          Navigator.of(context).pop();
                        }
                      },
                      child: Text(context.tr('already_registered')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    if (widget.embedded) return content;
    return Scaffold(appBar: AppBar(), body: content);
  }
}
