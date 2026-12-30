import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/admin_models.dart';
import '../models/place.dart';
import '../services/admin_service.dart';

/// État dédié à l'espace d'administration (F09) : vérification des droits,
/// chargement et mutations des lieux, passages RAG et avis. Aucune donnée
/// n'est inventée : tout provient de l'API backend (Supabase).
///
/// Les widgets ne parlent jamais directement au service : ils lisent cet état
/// et appellent ses méthodes. Toute erreur 401 déclenche [onUnauthorized]
/// (déconnexion propre + message « session expirée »).
class AdminState extends ChangeNotifier {
  final AdminService service;
  final Future<void> Function()? onUnauthorized;

  AdminState(this.service, {this.onUnauthorized});

  bool _disposed = false;
  bool _handlingUnauthorized = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // ----------------------------------------------------------- vérification
  bool verifying = false;
  bool verified = false;
  AdminException? verifyError;

  Future<void> verify() async {
    verifying = true;
    verifyError = null;
    _notify();
    try {
      await service.verifyAdmin();
      verified = true;
    } on AdminException catch (e) {
      verified = false;
      verifyError = await _capture(e);
    } catch (_) {
      verified = false;
      verifyError = await _capture(
        const AdminException(AdminErrorKind.generic),
      );
    } finally {
      verifying = false;
      _notify();
    }
  }

  // ------------------------------------------------------------------ lieux
  List<Place> places = [];
  bool placesLoading = false;
  bool placesLoaded = false;
  AdminException? placesError;

  Future<void> loadPlaces() async {
    placesLoading = true;
    placesError = null;
    _notify();
    try {
      places = await service.listPlaces();
      placesLoaded = true;
    } catch (e) {
      placesError = await _capture(e);
    } finally {
      placesLoading = false;
      _notify();
    }
  }

  // ----------------------------------------------------------- passages RAG
  List<AdminChunk> chunks = [];
  bool chunksLoading = false;
  bool chunksLoaded = false;
  AdminException? chunksError;
  String? chunkPlaceFilter;
  String? chunkLangFilter;

  Future<void> loadChunks() async {
    chunksLoading = true;
    chunksError = null;
    _notify();
    try {
      chunks = await service.listChunks(
        placeId: chunkPlaceFilter,
        lang: chunkLangFilter,
      );
      chunksLoaded = true;
    } catch (e) {
      chunksError = await _capture(e);
    } finally {
      chunksLoading = false;
      _notify();
    }
  }

  Future<void> setChunkFilters({String? placeId, String? lang}) {
    chunkPlaceFilter = placeId;
    chunkLangFilter = lang;
    return loadChunks();
  }

  // ------------------------------------------------------------------ avis
  List<AdminReview> reviews = [];
  bool reviewsLoading = false;
  bool reviewsLoaded = false;
  AdminException? reviewsError;

  Future<void> loadReviews() async {
    reviewsLoading = true;
    reviewsError = null;
    _notify();
    try {
      reviews = await service.listReviews();
      reviewsLoaded = true;
    } catch (e) {
      reviewsError = await _capture(e);
    } finally {
      reviewsLoading = false;
      _notify();
    }
  }

  // -------------------------------------------------------------- mutations
  final Set<String> _busy = {};
  bool isBusy(String key) => _busy.contains(key);

  Future<T> _mutate<T>(String key, Future<T> Function() action) async {
    _busy.add(key);
    _notify();
    try {
      return await action();
    } on AdminException catch (e) {
      await _capture(e);
      rethrow;
    } catch (_) {
      const error = AdminException(AdminErrorKind.generic);
      await _capture(error);
      throw error;
    } finally {
      _busy.remove(key);
      _notify();
    }
  }

  Future<Place> savePlace({String? id, required Map<String, dynamic> payload}) {
    final isNew = id == null || id.isEmpty;
    return _mutate<Place>('place:${id ?? 'new'}', () async {
      final saved = isNew
          ? await service.createPlace(payload)
          : await service.updatePlace(id, payload);
      // Un lieu modifié/créé régénère ses passages : on recharge les deux.
      await Future.wait([loadPlaces(), loadChunks()]);
      return saved;
    });
  }

  Future<void> deletePlace(String id) {
    return _mutate<void>('place:$id', () async {
      await service.deletePlace(id);
      await Future.wait([loadPlaces(), loadChunks(), loadReviews()]);
    });
  }

  Future<AdminChunk> createChunk({
    required String placeId,
    required String lang,
    required String content,
  }) {
    return _mutate<AdminChunk>('chunk:new', () async {
      final created = await service.createChunk(
        placeId: placeId,
        lang: lang,
        content: content,
      );
      await loadChunks();
      return created;
    });
  }

  Future<AdminChunk> updateChunk(String id, String content) {
    return _mutate<AdminChunk>('chunk:$id', () async {
      final updated = await service.updateChunk(id, content);
      await loadChunks();
      return updated;
    });
  }

  Future<void> deleteChunk(String id) {
    return _mutate<void>('chunk:$id', () async {
      await service.deleteChunk(id);
      await loadChunks();
    });
  }

  Future<AdminReview> moderateReview(String id, String status) {
    return _mutate<AdminReview>('review:$id', () async {
      final updated = await service.moderateReview(id, status);
      final index = reviews.indexWhere((r) => r.id == id);
      if (index >= 0) {
        reviews = List<AdminReview>.of(reviews)..[index] = updated;
      }
      return updated;
    });
  }

  Future<void> deleteReview(String id) {
    return _mutate<void>('review:$id', () async {
      await service.deleteReview(id);
      reviews = reviews.where((r) => r.id != id).toList();
    });
  }

  // ---------------------------------------------------------------- erreurs
  Future<AdminException> _capture(Object error) async {
    final exception = error is AdminException
        ? error
        : const AdminException(AdminErrorKind.generic);
    if (exception.kind == AdminErrorKind.unauthorized &&
        !_handlingUnauthorized) {
      _handlingUnauthorized = true;
      final callback = onUnauthorized;
      if (callback != null) {
        unawaited(callback());
      }
    }
    return exception;
  }
}
