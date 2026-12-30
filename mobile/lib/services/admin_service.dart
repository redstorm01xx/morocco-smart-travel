import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/app_config.dart';
import '../models/admin_models.dart';
import '../models/place.dart';

/// Nature d'une erreur renvoyée par l'API d'administration.
enum AdminErrorKind {
  /// 401 / aucun jeton : session expirée ou absente.
  unauthorized,

  /// 403 : le compte n'a pas le rôle administrateur côté serveur.
  forbidden,

  /// 404 : ressource introuvable.
  notFound,

  /// 409 : conflit (identifiant ou passage déjà existant).
  conflict,

  /// 400 / 422 : données refusées (message serveur dans [AdminException.detail]).
  validation,

  /// 502 / 503 : Supabase non configuré ou momentanément indisponible.
  unavailable,

  /// Backend injoignable ou délai dépassé.
  network,

  generic,
}

class AdminException implements Exception {
  final AdminErrorKind kind;
  final String? detail;
  final int? statusCode;

  const AdminException(this.kind, {this.detail, this.statusCode});

  @override
  String toString() => 'AdminException(${kind.name}, $statusCode)';
}

/// Client HTTP de l'API d'administration (`/admin/...`).
///
/// Chaque requête porte le jeton de session Supabase (`Authorization:
/// Bearer`). Le jeton provient d'une session Supabase Auth ; aucune clé
/// `service_role` ni aucun secret ne réside dans l'application Flutter : le
/// backend vérifie le jeton, lit le rôle dans `app_metadata` et agit côté
/// serveur. En cas de 401, une tentative de renouvellement de session est
/// faite une fois ; si elle échoue, l'erreur [AdminErrorKind.unauthorized]
/// permet à l'écran de déconnecter proprement l'utilisateur.
class AdminService {
  final String baseUrl;
  final http.Client _client;
  final Future<String?> Function() _tokenProvider;
  final Future<bool> Function() _refreshSession;

  AdminService({
    String? baseUrl,
    http.Client? client,
    Future<String?> Function()? tokenProvider,
    Future<bool> Function()? refreshSession,
  }) : baseUrl = (baseUrl ?? AppConfig.apiBaseUrl).replaceAll(
         RegExp(r'/+$'),
         '',
       ),
       _client = client ?? http.Client(),
       _tokenProvider = tokenProvider ?? (() async => null),
       _refreshSession = refreshSession ?? (() async => false);

  // ------------------------------------------------------------- transport
  Future<String?> _token() async {
    try {
      final value = await _tokenProvider();
      return (value == null || value.isEmpty) ? null : value;
    } catch (_) {
      return null;
    }
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    required String token,
  }) async {
    var uri = Uri.parse('$baseUrl$path');
    if (query != null && query.isNotEmpty) {
      uri = uri.replace(queryParameters: query);
    }
    final request = http.Request(method, uri);
    request.headers['Authorization'] = 'Bearer $token';
    request.headers['Accept'] = 'application/json';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final streamed = await _client.send(request);
    return http.Response.fromStream(streamed);
  }

  static String? _detailOf(http.Response response) {
    if (response.bodyBytes.isEmpty) return null;
    try {
      final payload = jsonDecode(utf8.decode(response.bodyBytes));
      if (payload is Map) {
        final detail = payload['detail'] ?? payload['message'];
        if (detail is String && detail.trim().isNotEmpty) {
          return detail.trim();
        }
        if (detail is List) {
          final parts = <String>[];
          for (final item in detail) {
            if (item is Map && item['msg'] != null) {
              parts.add(item['msg'].toString());
            }
          }
          if (parts.isNotEmpty) return parts.join(' ; ');
        }
      }
    } catch (_) {
      // Corps non JSON : aucun détail exploitable.
    }
    return null;
  }

  static AdminException _errorFor(http.Response response) {
    final detail = _detailOf(response);
    final status = response.statusCode;
    if (status == 401) {
      return AdminException(
        AdminErrorKind.unauthorized,
        detail: detail,
        statusCode: status,
      );
    }
    if (status == 403) {
      return AdminException(
        AdminErrorKind.forbidden,
        detail: detail,
        statusCode: status,
      );
    }
    if (status == 404) {
      return AdminException(
        AdminErrorKind.notFound,
        detail: detail,
        statusCode: status,
      );
    }
    if (status == 409) {
      return AdminException(
        AdminErrorKind.conflict,
        detail: detail,
        statusCode: status,
      );
    }
    if (status == 400 || status == 422) {
      return AdminException(
        AdminErrorKind.validation,
        detail: detail,
        statusCode: status,
      );
    }
    if (status == 502 || status == 503 || status >= 500) {
      return AdminException(
        AdminErrorKind.unavailable,
        detail: detail,
        statusCode: status,
      );
    }
    return AdminException(
      AdminErrorKind.generic,
      detail: detail,
      statusCode: status,
    );
  }

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
  }) async {
    var token = await _token();
    if (token == null) {
      throw const AdminException(
        AdminErrorKind.unauthorized,
        detail: 'missing_token',
      );
    }

    Future<http.Response> send(String currentToken) async {
      try {
        return await _send(
          method,
          path,
          query: query,
          body: body,
          token: currentToken,
        ).timeout(const Duration(seconds: 15));
      } on TimeoutException {
        throw const AdminException(AdminErrorKind.network);
      } on AdminException {
        rethrow;
      } catch (_) {
        throw const AdminException(AdminErrorKind.network);
      }
    }

    var response = await send(token);

    // Session peut-être expirée : une seule tentative de renouvellement.
    if (response.statusCode == 401) {
      bool refreshed = false;
      try {
        refreshed = await _refreshSession();
      } catch (_) {
        refreshed = false;
      }
      final newToken = refreshed ? await _token() : null;
      if (newToken != null && newToken != token) {
        response = await send(newToken);
      }
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _errorFor(response);
    }
    if (response.bodyBytes.isEmpty) return null;
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      throw const AdminException(AdminErrorKind.generic);
    }
  }

  // --------------------------------------------------------- authentification
  /// Vérifie côté serveur que la session courante porte bien le rôle admin.
  Future<void> verifyAdmin() async {
    await _request('GET', '/admin/me');
  }

  // ------------------------------------------------------------------ lieux
  Future<List<Place>> listPlaces() async {
    final data = await _request('GET', '/admin/places');
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((item) => Place.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<Place> createPlace(Map<String, dynamic> payload) async {
    final data = await _request('POST', '/admin/places', body: payload);
    return Place.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<Place> updatePlace(String id, Map<String, dynamic> payload) async {
    final data = await _request(
      'PUT',
      '/admin/places/${Uri.encodeComponent(id)}',
      body: payload,
    );
    return Place.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<void> deletePlace(String id) async {
    await _request('DELETE', '/admin/places/${Uri.encodeComponent(id)}');
  }

  // ---------------------------------------------------------- passages RAG
  Future<List<AdminChunk>> listChunks({String? placeId, String? lang}) async {
    final query = <String, String>{};
    if (placeId != null && placeId.isNotEmpty) query['place_id'] = placeId;
    if (lang != null && lang.isNotEmpty) query['lang'] = lang;
    final data = await _request('GET', '/admin/chunks', query: query);
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((item) => AdminChunk.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<AdminChunk> createChunk({
    required String placeId,
    required String lang,
    required String content,
  }) async {
    final data = await _request(
      'POST',
      '/admin/chunks',
      body: {'place_id': placeId, 'lang': lang, 'content': content},
    );
    return AdminChunk.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<AdminChunk> updateChunk(String id, String content) async {
    final data = await _request(
      'PUT',
      '/admin/chunks/${Uri.encodeComponent(id)}',
      body: {'content': content},
    );
    return AdminChunk.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<void> deleteChunk(String id) async {
    await _request('DELETE', '/admin/chunks/${Uri.encodeComponent(id)}');
  }

  // ------------------------------------------------------------------ avis
  Future<List<AdminReview>> listReviews() async {
    final data = await _request('GET', '/admin/reviews');
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((item) => AdminReview.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<AdminReview> moderateReview(String id, String status) async {
    final data = await _request(
      'PATCH',
      '/admin/reviews/${Uri.encodeComponent(id)}',
      body: {'status': status},
    );
    return AdminReview.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<void> deleteReview(String id) async {
    await _request('DELETE', '/admin/reviews/${Uri.encodeComponent(id)}');
  }
}
