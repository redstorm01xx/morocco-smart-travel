import 'package:flutter/material.dart';

import '../core/app_theme.dart';

/// Centre le contenu et borne sa largeur sur les grands écrans (web,
/// tablette) sans modifier la mise en page mobile.
class ContentFrame extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const ContentFrame({
    super.key,
    required this.child,
    this.maxWidth = AppTheme.readingMaxWidth,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// Titre d'AppBar aligné sur le bord gauche du contenu centré (et non sur
/// le bord de la fenêtre) lorsque l'écran est large.
class FrameAppBarTitle extends StatelessWidget {
  final String text;
  final double maxWidth;

  const FrameAppBarTitle(
    this.text, {
    super.key,
    this.maxWidth = AppTheme.homeMaxWidth,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
      ),
    );
  }
}

/// Libellé de groupe discret (filtres, sections de formulaire).
class GroupLabel extends StatelessWidget {
  final String text;
  final EdgeInsetsGeometry padding;

  const GroupLabel(this.text, {super.key, this.padding = EdgeInsets.zero});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: AppTheme.bodyFont,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppTheme.textSecondary,
        ),
      ),
    );
  }
}
