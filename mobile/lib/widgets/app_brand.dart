import 'package:flutter/material.dart';

import '../core/app_theme.dart';

/// Emblème de marque Morocco Smart Travel (décliné depuis `logos/`).
/// L'emblème est en encre sur fond transparent : [framed] lui donne un
/// médaillon papier pour les surfaces sombres (rail, en-tête).
class BrandMark extends StatelessWidget {
  final double size;
  final bool framed;

  const BrandMark({super.key, this.size = 44, this.framed = true});

  @override
  Widget build(BuildContext context) {
    final mark = Image.asset(
      'assets/images/branding/brand_mark.png',
      height: size * 0.72,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      semanticLabel: 'Morocco Smart Travel',
    );
    if (!framed) {
      return SizedBox(
        width: size,
        height: size,
        child: Center(child: mark),
      );
    }
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: mark,
    );
  }
}

/// Logotype horizontal « Morocco Smart Travel » (emblème + nom).
class BrandLockup extends StatelessWidget {
  final double height;

  const BrandLockup({super.key, this.height = 58});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/branding/brand_lockup.png',
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      semanticLabel: 'Morocco Smart Travel',
    );
  }
}
