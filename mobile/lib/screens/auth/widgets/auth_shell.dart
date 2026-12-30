import 'package:flutter/material.dart';

import '../../../core/app_localizations.dart';
import '../../../core/app_theme.dart';
import '../../../widgets/app_brand.dart';

/// Cadre commun aux écrans Connexion et Inscription : une photo forte,
/// un message clair, puis le formulaire. Sur grand écran, les deux côtés
/// se répondent ; sur mobile, la photo ouvre la page.
class AuthShell extends StatelessWidget {
  final Widget child;

  const AuthShell({super.key, required this.child});

  Widget _photoPanel(BuildContext context, {required bool wide}) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/places/jardin-majorelle.jpg',
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Container(color: AppTheme.teal),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x26000000), Color(0x7A141A16), Color(0xEA141A16)],
              stops: [0.0, 0.48, 1.0],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.all(wide ? 48 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const BrandMark(size: 52),
              const Spacer(),
              if (wide) ...[
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Text(
                    context.tr('auth_panel_title'),
                    style: const TextStyle(
                      fontFamily: AppTheme.displayFont,
                      fontSize: 52,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      height: 0.98,
                      letterSpacing: -1.8,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: Text(
                    context.tr('auth_panel_caption'),
                    style: const TextStyle(
                      fontFamily: AppTheme.bodyFont,
                      fontSize: 16,
                      color: Color(0xDDF8F4EE),
                      height: 1.55,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
              ] else ...[
                Text(
                  context.tr('app_title'),
                  style: const TextStyle(
                    fontFamily: AppTheme.displayFont,
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 1.05,
                    letterSpacing: -0.8,
                  ),
                ),
                const SizedBox(height: 6),
              ],
              Text(
                context.tr('app_tagline'),
                style: const TextStyle(
                  fontFamily: AppTheme.bodyFont,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xCFF8F4EE),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 960;

    if (wide) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Expanded(
                  flex: 11,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: _photoPanel(context, wide: true),
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  flex: 9,
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 28,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: child,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            SizedBox(height: 280, child: _photoPanel(context, wide: false)),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: child,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
