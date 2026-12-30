import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_localizations.dart';
import '../../core/app_theme.dart';
import '../../services/admin_service.dart';
import '../../state/admin_state.dart';
import '../../state/app_state.dart';
import '../../widgets/app_brand.dart';
import '../../widgets/layout.dart';
import 'admin_chunks_tab.dart';
import 'admin_places_tab.dart';
import 'admin_reviews_tab.dart';
import 'admin_widgets.dart';

/// Entrée de l'espace d'administration (F09).
///
/// Double garde :
/// 1. côté client, [AppState.isAdmin] lit `app_metadata.role` de la session
///    Supabase (jamais `user_metadata`) ; un compte non admin voit un refus
///    clair, même en cas d'accès direct à la route ;
/// 2. côté serveur, `/admin/me` revérifie le jeton et le rôle avant
///    d'afficher les écrans ; toute réponse 401 déconnecte proprement la
///    session avec un message explicite.
class AdminScreen extends StatefulWidget {
  /// Service injectable (tests) ; par défaut celui d'[AppState].
  final AdminService? service;

  const AdminScreen({super.key, this.service});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  late final AdminState _adminState;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    _adminState = AdminState(
      widget.service ?? app.adminService,
      onUnauthorized: _handleUnauthorized,
    );
    if (app.isAdmin) {
      unawaited(_verify());
    }
  }

  /// Session expirée / invalide côté serveur : déconnexion propre puis retour
  /// à la racine de la navigation pour que l'écran de connexion (et son
  /// message « session expirée ») soit réellement visible.
  Future<void> _handleUnauthorized() async {
    final app = context.read<AppState>();
    await app.expireSession();
    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _verify() async {
    await _adminState.verify();
    if (!mounted || !_adminState.verified) return;
    // Chargements indépendants : chaque onglet gère son propre état.
    unawaited(_adminState.loadPlaces());
    unawaited(_adminState.loadChunks());
    unawaited(_adminState.loadReviews());
  }

  @override
  void dispose() {
    _adminState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return ChangeNotifierProvider<AdminState>.value(
      value: _adminState,
      child: Builder(
        builder: (context) {
          if (!app.isAdmin) {
            return _AdminGateScaffold(
              child: AdminErrorView(
                title: context.tr('admin_access_denied_title'),
                message: context.tr('admin_access_denied_body'),
                error: const AdminException(AdminErrorKind.forbidden),
              ),
            );
          }
          final admin = context.watch<AdminState>();
          final verifyError = admin.verifyError;
          if (verifyError != null) {
            final forbidden = verifyError.kind == AdminErrorKind.forbidden;
            return _AdminGateScaffold(
              child: AdminErrorView(
                title: context.tr(
                  forbidden ? 'admin_access_denied_title' : 'admin_title',
                ),
                error: verifyError,
                onRetry:
                    verifyError.kind == AdminErrorKind.unauthorized ||
                        verifyError.kind == AdminErrorKind.forbidden
                    ? null
                    : _verify,
              ),
            );
          }
          if (!admin.verified) {
            return _AdminGateScaffold(
              child: AdminLoadingView(label: context.tr('admin_verifying')),
            );
          }
          return const _AdminHome();
        },
      ),
    );
  }
}

/// Coquille commune aux états de garde (vérification, refus, erreur).
class _AdminGateScaffold extends StatelessWidget {
  final Widget child;

  const _AdminGateScaffold({required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: FrameAppBarTitle(
          context.tr('admin_title'),
          maxWidth: AppTheme.homeMaxWidth,
        ),
      ),
      body: SafeArea(
        top: false,
        child: ContentFrame(maxWidth: AppTheme.homeMaxWidth, child: child),
      ),
    );
  }
}

/// Écran d'administration une fois les droits vérifiés : trois espaces
/// (lieux, documents RAG, avis) en barre d'onglets sur mobile et en rail
/// latéral sur les écrans larges.
class _AdminHome extends StatefulWidget {
  const _AdminHome();

  @override
  State<_AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<_AdminHome> {
  int _index = 0;

  Future<void> _refresh() async {
    final admin = context.read<AdminState>();
    switch (_index) {
      case 0:
        await admin.loadPlaces();
      case 1:
        await admin.loadChunks();
      default:
        await admin.loadReviews();
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminState>();
    final items = [
      (
        icon: Icons.place_outlined,
        selectedIcon: Icons.place,
        label: context.tr('admin_tab_places'),
      ),
      (
        icon: Icons.description_outlined,
        selectedIcon: Icons.description,
        label: context.tr('admin_tab_chunks'),
      ),
      (
        icon: Icons.rate_review_outlined,
        selectedIcon: Icons.rate_review,
        label: context.tr('admin_tab_reviews'),
      ),
    ];
    final loading =
        admin.placesLoading || admin.chunksLoading || admin.reviewsLoading;
    final appBar = AppBar(
      title: FrameAppBarTitle(
        context.tr('admin_title'),
        maxWidth: AppTheme.homeMaxWidth,
      ),
      actions: [
        IconButton(
          tooltip: context.tr('admin_refresh'),
          onPressed: loading ? null : _refresh,
          icon: const Icon(Icons.refresh),
        ),
      ],
    );

    final wide = MediaQuery.sizeOf(context).width >= 960;
    if (wide) {
      return Scaffold(
        appBar: appBar,
        body: SafeArea(
          top: false,
          child: Row(
            children: [
              NavigationRail(
                selectedIndex: _index,
                onDestinationSelected: (index) =>
                    setState(() => _index = index),
                labelType: NavigationRailLabelType.all,
                groupAlignment: -0.9,
                leading: const Padding(
                  padding: EdgeInsets.only(top: 12, bottom: 18),
                  child: BrandMark(size: 48),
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
              Expanded(child: _AdminPages(index: _index)),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: appBar,
      body: _AdminPages(index: _index),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppTheme.border)),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (index) => setState(() => _index = index),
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

/// Conserve l'état de chaque onglet (filtres, positions de défilement).
class _AdminPages extends StatelessWidget {
  final int index;

  const _AdminPages({required this.index});

  @override
  Widget build(BuildContext context) {
    return IndexedStack(
      index: index,
      children: const [AdminPlacesTab(), AdminChunksTab(), AdminReviewsTab()],
    );
  }
}
