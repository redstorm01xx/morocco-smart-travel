import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_localizations.dart';
import '../../core/app_theme.dart';
import '../../services/auth_service.dart';
import '../../state/app_state.dart';
import 'register_screen.dart';
import 'widgets/auth_widgets.dart';

/// Écran Connexion de la maquette : e-mail, mot de passe,
/// « Se connecter », lien « créer un compte » (F01).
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.trPeek('error_generic'))),
      );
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
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AuthHeader(),
                    const SizedBox(height: 28),
                    Text(
                      context.tr('login_title'),
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      context.tr('login_subtitle'),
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
                          : Text(context.tr('login_button')),
                    ),
                    const SizedBox(height: 16),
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
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () => setState(() => _showRegister = true),
                      child: Text(context.tr('register_link')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
