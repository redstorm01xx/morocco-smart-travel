import 'package:flutter/material.dart';

import '../../../core/app_localizations.dart';
import '../../../core/app_theme.dart';

/// En-tête commun aux écrans d'authentification.
class AuthHeader extends StatelessWidget {
  const AuthHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: AppTheme.accent.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.border),
          ),
          child: const Icon(
            Icons.explore_outlined,
            size: 36,
            color: AppTheme.accent,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          context.tr('app_title'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          context.tr('app_tagline'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 13,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}

/// Carte d'information (mode démo / Supabase) sous le bouton principal.
class AuthBannerCard extends StatelessWidget {
  final IconData icon;
  final String text;

  const AuthBannerCard({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: AppTheme.textSecondary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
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
    );
  }
}

/// Champ e-mail avec validation simple.
class EmailField extends StatelessWidget {
  final TextEditingController controller;

  const EmailField({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.emailAddress,
      autocorrect: false,
      decoration: InputDecoration(
        labelText: context.tr('email_label'),
        hintText: context.tr('email_hint'),
        prefixIcon: const Icon(Icons.email_outlined),
      ),
      validator: (value) {
        final v = value?.trim() ?? '';
        if (v.isEmpty || !v.contains('@') || !v.contains('.')) {
          return context.trPeek('error_invalid_email');
        }
        return null;
      },
    );
  }
}

/// Champ mot de passe avec bascule de visibilité et longueur minimale.
class PasswordField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final bool obscure;
  final VoidCallback onToggleObscure;
  final String? Function(String?)? validator;

  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    required this.obscure,
    required this.onToggleObscure,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      autocorrect: false,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          onPressed: onToggleObscure,
          icon: Icon(obscure ? Icons.visibility : Icons.visibility_off),
        ),
      ),
      validator: validator ??
          (value) {
            if (value == null || value.length < 6) {
              return context.trPeek('error_password_short');
            }
            return null;
          },
    );
  }
}

/// Traduit les codes d'erreur d'authentification du service.
String authErrorMessage(BuildContext context, String code) {
  switch (code) {
    case 'invalid_email':
      return context.trPeek('error_invalid_email');
    case 'password_short':
      return context.trPeek('error_password_short');
    case 'password_mismatch':
      return context.trPeek('error_password_mismatch');
    case 'account_exists':
      return context.trPeek('error_account_exists');
    case 'no_account':
      return context.trPeek('error_no_account');
    case 'wrong_credentials':
      return context.trPeek('error_wrong_credentials');
    case 'consent_required':
      return context.trPeek('consent_required');
    default:
      return context.trPeek('error_generic');
  }
}
