import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_localizations.dart';
import '../../core/app_theme.dart';
import '../../services/auth_service.dart';
import '../../state/app_state.dart';
import 'register_screen.dart';
import 'widgets/auth_shell.dart';
import 'widgets/auth_widgets.dart';

/// Écran Connexion (F01) : e-mail, mot de passe, « Se connecter » et
/// lien vers l'inscription.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _loading = false;
  bool _obscure = true;
  bool _showRegister = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await context.read<AppState>().login(
        _emailController.text,
        _passwordController.text,
      );
      // La navigation (onboarding ou accueil) est gérée par le gate dans
      // main.dart dès que la session est renseignée.
    } on AuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(authErrorMessage(context, e.code))),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.trPeek('error_generic'))));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_showRegister) {
      // Scaffold : ancêtre Material requis par les champs de saisie.
      return Scaffold(
        body: RegisterScreen(
          embedded: true,
          onSwitchToLogin: () => setState(() => _showRegister = false),
        ),
      );
    }
    final state = context.watch<AppState>();
    return AuthShell(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.tr('login_title'),
              style: Theme.of(context).textTheme.displaySmall,
            ),
            const SizedBox(height: 8),
            Text(
              context.tr('login_subtitle'),
              style: const TextStyle(
                fontFamily: AppTheme.bodyFont,
                fontSize: 14.5,
                color: AppTheme.textSecondary,
                height: 1.5,
              ),
            ),
            if (state.sessionNotice != null) ...[
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.danger.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.lock_clock_outlined,
                      color: AppTheme.danger,
                      size: 19,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        context.tr(state.sessionNotice!),
                        style: const TextStyle(
                          fontFamily: AppTheme.bodyFont,
                          fontSize: 13.5,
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
            const SizedBox(height: 26),
            EmailField(controller: _emailController),
            const SizedBox(height: 14),
            PasswordField(
              controller: _passwordController,
              label: context.tr('password_label'),
              hint: context.tr('password_hint'),
              obscure: _obscure,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              onToggleObscure: () =>
                  setState(() => _obscure = !_obscure),
            ),
            const SizedBox(height: 22),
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
                  : Text(context.tr('login_button')),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => setState(() => _showRegister = true),
              child: Text(context.tr('register_link')),
            ),
            const SizedBox(height: 12),
            AuthBannerCard(
              icon: state.isDemoMode
                  ? Icons.info_outline
                  : Icons.verified_user_outlined,
              text: context.tr(
                state.isDemoMode
                    ? 'demo_mode_banner'
                    : 'supabase_mode_banner',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
