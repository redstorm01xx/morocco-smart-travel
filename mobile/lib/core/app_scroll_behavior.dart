import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Comportement de défilement commun : autorise le glisser-déposer à la
/// souris et au trackpad (utile pour les carrousels horizontaux sur le web)
/// tout en conservant les barres de défilement Material.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.unknown,
  };
}
