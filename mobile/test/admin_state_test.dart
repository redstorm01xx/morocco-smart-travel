import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:morocco_smart_travel/services/admin_service.dart';
import 'package:morocco_smart_travel/state/admin_state.dart';

http.Response _json(Object body, [int status = 200]) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

Map<String, dynamic> _placeJson({String id = 'jardin-majorelle'}) => {
  'id': id,
  'name_fr': 'Jardin Majorelle',
  'name_en': 'Majorelle Garden',
  'city': 'Marrakech',
  'category': 'nature',
  'description_fr': 'Jardin bleu et jaune.',
  'description_en': 'Blue and yellow garden.',
  'hours_fr': '8h-18h',
  'hours_en': '8am-6pm',
  'price_fr': '150 DH',
  'price_en': '150 MAD',
  'price_level': 2,
  'address_fr': 'Rue Yves Saint Laurent',
  'address_en': 'Yves Saint Laurent Street',
  'rating': 4.6,
  'reviews_count': 0,
  'tags': ['jardin'],
  'image_url': '',
  'image_credit': '',
};

Map<String, dynamic> _chunkJson({
  String id = 'chunk-1',
  String content = 'Un jardin remarquable au cœur de Marrakech.',
}) => {
  'id': id,
  'place_id': 'jardin-majorelle',
  'place_name_fr': 'Jardin Majorelle',
  'place_name_en': 'Majorelle Garden',
  'city': 'Marrakech',
  'category': 'nature',
  'lang': 'fr',
  'content': content,
  'created_at': '2026-01-01T10:00:00Z',
};

Map<String, dynamic> _reviewJson({
  String id = 'review-1',
  String status = 'visible',
}) => {
  'id': id,
  'place_id': 'jardin-majorelle',
  'place_name_fr': 'Jardin Majorelle',
  'place_name_en': 'Majorelle Garden',
  'author_email': 'voyageur@example.test',
  'rating': 4,
  'comment': 'Très belle visite.',
  'created_at': '2026-02-01T10:00:00Z',
  'moderation_status': status,
  'moderated_by': null,
  'moderated_at': null,
};

void main() {
  test('verify : 403 refused, aucun rappel de déconnexion', () async {
    var unauthorizedCalls = 0;
    final state = AdminState(
      AdminService(
        baseUrl: 'http://api.test',
        client: MockClient((request) async {
          return _json({'detail': 'Accès réservé aux administrateurs.'}, 403);
        }),
        tokenProvider: () async => 'jeton',
      ),
      onUnauthorized: () async => unauthorizedCalls++,
    );

    await state.verify();

    expect(state.verified, isFalse);
    expect(state.verifyError?.kind, AdminErrorKind.forbidden);
    expect(unauthorizedCalls, 0);
    state.dispose();
  });

  test('verify : 401 déclenche la déconnexion une seule fois', () async {
    var unauthorizedCalls = 0;
    final state = AdminState(
      AdminService(
        baseUrl: 'http://api.test',
        client: MockClient((request) async {
          return _json({'detail': 'invalid JWT'}, 401);
        }),
        tokenProvider: () async => 'jeton',
        refreshSession: () async => false,
      ),
      onUnauthorized: () async => unauthorizedCalls++,
    );

    await state.verify();
    expect(state.verified, isFalse);
    expect(state.verifyError?.kind, AdminErrorKind.unauthorized);
    expect(unauthorizedCalls, 1);

    // Un second 401 (autre onglet) ne redéclenche pas la déconnexion.
    await state.loadPlaces();
    expect(state.placesError?.kind, AdminErrorKind.unauthorized);
    expect(unauthorizedCalls, 1);
    state.dispose();
  });

  test('chargements, mutations et rechargements cohérents', () async {
    final requests = <String>[];
    var places = [_placeJson()];
    var chunks = [_chunkJson()];
    var reviews = [_reviewJson()];

    final state = AdminState(
      AdminService(
        baseUrl: 'http://api.test',
        client: MockClient((request) async {
          final path = request.url.path;
          requests.add('${request.method} $path');
          if (path == '/admin/me') {
            return _json({'ok': true, 'email': 'admin@example.test'});
          }
          if (path == '/admin/places') {
            if (request.method == 'GET') return _json(places);
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            final created = {
              ..._placeJson(id: (body['id'] as String?) ?? 'nouveau-lieu'),
              ...body,
              'reviews_count': 0,
            };
            places = [...places, created];
            return _json(created, 201);
          }
          if (path.startsWith('/admin/places/')) {
            final id = path.split('/').last;
            if (request.method == 'DELETE') {
              places = places.where((p) => p['id'] != id).toList();
              chunks = [];
              reviews = [];
              return http.Response('', 204);
            }
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            final updated = {..._placeJson(id: id), ...body};
            places = [for (final p in places) p['id'] == id ? updated : p];
            return _json(updated);
          }
          if (path == '/admin/chunks') {
            if (request.method == 'GET') return _json(chunks);
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            final created = _chunkJson(
              id: 'chunk-2',
              content: body['content'] as String,
            );
            chunks = [...chunks, created];
            return _json(created, 201);
          }
          if (path.startsWith('/admin/chunks/')) {
            final id = path.split('/').last;
            if (request.method == 'DELETE') {
              chunks = chunks.where((c) => c['id'] != id).toList();
              return http.Response('', 204);
            }
            if (!chunks.any((c) => c['id'] == id)) {
              return _json({'detail': 'Passage introuvable.'}, 404);
            }
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            final updated = {..._chunkJson(id: id), 'content': body['content']};
            chunks = [for (final c in chunks) c['id'] == id ? updated : c];
            return _json(updated);
          }
          if (path == '/admin/reviews') return _json(reviews);
          if (path.startsWith('/admin/reviews/')) {
            final id = path.split('/').last;
            if (request.method == 'DELETE') {
              reviews = reviews.where((r) => r['id'] != id).toList();
              return http.Response('', 204);
            }
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            final updated = {
              ..._reviewJson(id: id),
              'moderation_status': body['status'],
              'moderated_by': 'admin-uuid',
            };
            reviews = [for (final r in reviews) r['id'] == id ? updated : r];
            return _json(updated);
          }
          return _json({'detail': 'not found'}, 404);
        }),
        tokenProvider: () async => 'jeton-admin',
      ),
    );

    await state.verify();
    expect(state.verified, isTrue);

    await state.loadPlaces();
    await state.loadChunks();
    await state.loadReviews();
    expect(state.places.single.id, 'jardin-majorelle');
    expect(state.chunks.single.placeName(false), 'Jardin Majorelle');
    expect(state.reviews.single.isHidden, isFalse);

    // Création d'un lieu : liste et passages rechargés.
    final created = await state.savePlace(
      payload: {
        'name_fr': 'Nouveau lieu',
        'city': 'Fès',
        'category': 'culture',
      },
    );
    expect(created.nameFr, 'Nouveau lieu');
    expect(state.places, hasLength(2));

    // Modification du lieu.
    final updated = await state.savePlace(
      id: 'jardin-majorelle',
      payload: {'name_fr': 'Jardin Majorelle rénové'},
    );
    expect(updated.nameFr, 'Jardin Majorelle rénové');
    expect(
      state.places.firstWhere((p) => p.id == 'jardin-majorelle').nameFr,
      'Jardin Majorelle rénové',
    );

    // Passages : création, édition, suppression.
    final createdChunk = await state.createChunk(
      placeId: 'jardin-majorelle',
      lang: 'fr',
      content: 'Nouveau passage sur le jardin.',
    );
    expect(createdChunk.id, 'chunk-2');
    expect(state.chunks, hasLength(2));

    final editedChunk = await state.updateChunk(
      'chunk-2',
      'Passage corrigé sur le jardin.',
    );
    expect(editedChunk.content, 'Passage corrigé sur le jardin.');
    expect(
      state.chunks.firstWhere((c) => c.id == 'chunk-2').content,
      'Passage corrigé sur le jardin.',
    );

    await state.deleteChunk('chunk-2');
    expect(state.chunks, hasLength(1));

    // Avis : masquage puis suppression.
    final hidden = await state.moderateReview('review-1', 'hidden');
    expect(hidden.isHidden, isTrue);
    expect(state.reviews.single.isHidden, isTrue);

    await state.deleteReview('review-1');
    expect(state.reviews, isEmpty);

    // Suppression du lieu : tout est rechargé.
    await state.deletePlace('jardin-majorelle');
    expect(state.places.map((p) => p.id), ['nouveau-lieu']);
    expect(state.chunks, isEmpty);
    expect(state.reviews, isEmpty);
    expect(state.isBusy('place:jardin-majorelle'), isFalse);

    // Le détail d'une erreur métier remonte à l'appelant.
    await expectLater(
      state.updateChunk('inconnu', 'Texte quelconque et suffisant.'),
      throwsA(
        isA<AdminException>().having(
          (e) => e.kind,
          'kind',
          AdminErrorKind.notFound,
        ),
      ),
    );
    expect(state.isBusy('chunk:inconnu'), isFalse);
    state.dispose();
  });
}
