import 'package:flutter/material.dart';

import '../core/app_localizations.dart';
import '../core/app_theme.dart';
import '../widgets/app_brand.dart';
import 'tabs/assistant_tab.dart';
import 'tabs/explore_tab.dart';
import 'tabs/favorites_tab.dart';
import 'tabs/home_tab.dart';
import 'tabs/profile_tab.dart';

/// Navigation principale : Accueil, Explorer, Assistant, Favoris, Profil.
/// Barre d'onglets sur mobile, rail latéral sur les écrans larges (web,
/// tablette). La fiche d'un lieu s'ouvre en plein écran par-dessus.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  void _goTo(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        icon: Icons.home_outlined,
        selectedIcon: Icons.home_rounded,
        label: context.tr('nav_home'),
      ),
      (
        icon: Icons.explore_outlined,
        selectedIcon: Icons.explore_rounded,
        label: context.tr('nav_explore'),
      ),
      (
        icon: Icons.chat_bubble_outline_rounded,
        selectedIcon: Icons.chat_bubble_rounded,
        label: context.tr('nav_assistant'),
      ),
      (
        icon: Icons.favorite_border_rounded,
        selectedIcon: Icons.favorite_rounded,
        label: context.tr('nav_favorites'),
      ),
      (
        icon: Icons.person_outline_rounded,
        selectedIcon: Icons.person_rounded,
        label: context.tr('nav_profile'),
      ),
    ];

    final pages = [
      HomeTab(onGoExplore: () => _goTo(1)),
      const ExploreTab(),
      const AssistantTab(),
      FavoritesTab(onDiscover: () => _goTo(1)),
      const ProfileTab(),
    ];

    final wide = MediaQuery.sizeOf(context).width >= 980;
    final body = IndexedStack(index: _index, children: pages);

    if (wide) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        body: SafeArea(
          child: Row(
            children: [
              Container(
                width: 96,
                margin: const EdgeInsets.fromLTRB(16, 16, 0, 16),
                decoration: BoxDecoration(
                  color: AppTheme.ink,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: NavigationRail(
                  selectedIndex: _index,
                  onDestinationSelected: _goTo,
                  labelType: NavigationRailLabelType.all,
                  minWidth: 96,
                  groupAlignment: -0.55,
                  backgroundColor: Colors.transparent,
                  leading: const Padding(
                    padding: EdgeInsets.only(top: 18, bottom: 24),
                    child: BrandMark(size: 46),
                  ),
                  destinations: [
                    for (final item in items)
                      NavigationRailDestination(
                        icon: Icon(item.icon),
                        selectedIcon: Icon(item.selectedIcon),
                        label: Text(item.label),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
                  child: body,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: body,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppTheme.ink,
          border: Border(top: BorderSide(color: Color(0xFF2A3430))),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _goTo,
          backgroundColor: Colors.transparent,
          destinations: [
            for (final item in items)
              NavigationDestination(
                icon: Icon(item.icon),
                selectedIcon: Icon(item.selectedIcon),
                label: item.label,
              ),
          ],
        ),
      ),
    );
  }
}
