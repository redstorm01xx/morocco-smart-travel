import 'package:flutter/material.dart';

/// Rangée de puces de filtre : défilement horizontal sur mobile, retour à la
/// ligne automatique dès que la largeur le permet (web, tablette).
class AdaptiveChipBar extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final double wrapBreakpoint;
  final double spacing;
  final double runSpacing;

  const AdaptiveChipBar({
    super.key,
    required this.children,
    this.padding = EdgeInsets.zero,
    this.wrapBreakpoint = 640,
    this.spacing = 8,
    this.runSpacing = 8,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= wrapBreakpoint) {
          return Padding(
            padding: padding,
            child: Wrap(
              spacing: spacing,
              runSpacing: runSpacing,
              children: children,
            ),
          );
        }
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: padding,
          child: Row(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) SizedBox(width: spacing),
                children[i],
              ],
            ],
          ),
        );
      },
    );
  }
}
