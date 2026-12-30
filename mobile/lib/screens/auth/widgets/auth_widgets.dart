import 'package:flutter/material.dart';

import '../../../core/app_localizations.dart';
import '../../../core/app_theme.dart';

/// Note discrète (mode démo / Supabase) sous les actions du formulaire.
class AuthBannerCard extends StatelessWidget {
  final IconData icon;
  final String text;

  const AuthBannerCard({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: AppTheme.textSecondary),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontFamily: AppTheme.bodyFont,
              fontSize: 12.5,
              color: AppTheme.textSecondary,
              height: 1.45,
            ),
          ),
        ),
      ],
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
      textInputAction: TextInputAction.next,
      autofillHints: const [AutofillHints.email],
      autocorrect: false,
      enableSuggestions: false,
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
  final TextInputAction textInputAction;
  final void Function(String)? onSubmitted;

  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    required this.obscure,
    required this.onToggleObscure,
    this.validator,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: textInputAction,
      onFieldSubmitted: onSubmitted,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          onPressed: onToggleObscure,
          tooltip: context.tr(obscure ? 'show_password' : 'hide_password'),
          icon: Icon(obscure ? Icons.visibility : Icons.visibility_off),
        ),
      ),
      validator:
          validator ??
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
    case 'network':
      return context.trPeek('error_network');
    case 'consent_required':
      return context.trPeek('consent_required');
    default:
      return context.trPeek('error_generic');
  }
}
