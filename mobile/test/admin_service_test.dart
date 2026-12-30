import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:morocco_smart_travel/services/admin_service.dart';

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
  'reviews_count': 12,
  'tags': ['jardin'],
  'image_url': '',
  'image_credit': '',
};

void main() {
  test('ajoute le jeton Bearer et lit la liste des lieux', () async {
    String? seenAuth;
    String? seenPath;
    final service = AdminService(
      baseUrl: 'http://api.test/',
      client: MockClient((request) async {
        seenAuth = request.headers['authorization'];
        seenPath = request.url.path;
        return _json([_placeJson()]);
      }),
      tokenProvider: () async => 'jeton-admin',
    );

    final places = await service.listPlaces();
    expect(seenAuth, 'Bearer jeton-admin');
    expect(seenPath, '/admin/places');
    expect(places, hasLength(1));
    expect(places.first.id, 'jardin-majorelle');
    expect(places.first.nameFr, 'Jardin Majorelle');
    expect(places.first.city, 'Marrakech');
  });

  test('401 : renouvelle la session puis réessaie une seule fois', () async {
    final seenTokens = <String>[];
    var refreshCalls = 0;
    var token = 'jeton-expire';
    final service = AdminService(
      baseUrl: 'http://api.test',
      client: MockClient((request) async {
        final auth = request.headers['authorization'] ?? '';
        seenTokens.add(auth);
        if (auth == 'Bearer jeton-expire') {
          return _json({'detail': 'Token expired'}, 401);
        }
        return _json({'ok': true, 'email': 'admin@example.test'});
      }),
      tokenProvider: () async => token,
      refreshSession: () async {
        refreshCalls++;
        token = 'jeton-renouvele';
        return true;
      },
    );

    await service.verifyAdmin();

    expect(refreshCalls, 1);
    expect(seenTokens, ['Bearer jeton-expire', 'Bearer jeton-renouvele']);
  });

  test('401 persistant : erreur unauthorized, pas de boucle infinie', () async {
    var refreshCalls = 0;
    var requests = 0;
    final service = AdminService(
      baseUrl: 'http://api.test',
      client: MockClient((request) async {
        requests++;
        return _json({'detail': 'invalid JWT'}, 401);
      }),
      tokenProvider: () async => 'jeton',
      refreshSession: () async {
        refreshCalls++;
        return true;
      },
    );

    await expectLater(
      service.listPlaces(),
      throwsA(
        isA<AdminException>()
            .having((e) => e.kind, 'kind', AdminErrorKind.unauthorized)
            .having((e) => e.statusCode, 'statusCode', 401),
      ),
    );
    // Le jeton n'a pas changé : inutile de réessayer avec le même.
    expect(requests, 1);
    expect(refreshCalls, 1);
  });

  test(
    '401 après renouvellement effectif : une seule nouvelle tentative',
    () async {
      var refreshCalls = 0;
      var requests = 0;
      var token = 'jeton-1';
      final service = AdminService(
        baseUrl: 'http://api.test',
        client: MockClient((request) async {
          requests++;
          return _json({'detail': 'invalid JWT'}, 401);
        }),
        tokenProvider: () async => token,
        refreshSession: () async {
          refreshCalls++;
          token = 'jeton-2';
          return true;
        },
      );

      await expectLater(
        service.verifyAdmin(),
        throwsA(
          isA<AdminException>().having(
            (e) => e.kind,
            'kind',
            AdminErrorKind.unauthorized,
          ),
        ),
      );
      expect(requests, 2);
      expect(refreshCalls, 1);
    },
  );

  test('401 avec échec du renouvellement : erreur unauthorized', () async {
    var requests = 0;
    final service = AdminService(
      baseUrl: 'http://api.test',
      client: MockClient((request) async {
        requests++;
        return _json({'detail': 'invalid JWT'}, 401);
      }),
      tokenProvider: () async => 'jeton',
      refreshSession: () async => false,
    );

    await expectLater(
      service.listReviews(),
      throwsA(
        isA<AdminException>().having(
          (e) => e.kind,
          'kind',
          AdminErrorKind.unauthorized,
        ),
      ),
    );
    expect(requests, 1);
  });

  test('sans jeton : refus immédiat sans appel réseau', () async {
    var requests = 0;
    final service = AdminService(
      baseUrl: 'http://api.test',
      client: MockClient((request) async {
        requests++;
        return _json([]);
      }),
      tokenProvider: () async => null,
    );

    await expectLater(
      service.verifyAdmin(),
      throwsA(
        isA<AdminException>().having(
          (e) => e.kind,
          'kind',
          AdminErrorKind.unauthorized,
        ),
      ),
    );
    expect(requests, 0);
  });

  test('mappe les statuts d\'erreur vers des erreurs typées', () async {
    var status = 403;
    String? payload;
    final service = AdminService(
      baseUrl: 'http://api.test',
      client: MockClient((request) async {
        if (status == 204) return http.Response('', 204);
        return _json({'detail': payload ?? ''}, status);
      }),
      tokenProvider: () async => 'jeton',
    );

    Future<void> expectKind(int code, AdminErrorKind kind) async {
      status = code;
      payload = 'message-$code';
      await expectLater(
        service.listChunks(),
        throwsA(
          isA<AdminException>()
              .having((e) => e.kind, 'kind', kind)
              .having((e) => e.statusCode, 'statusCode', code),
        ),
      );
    }

    await expectKind(403, AdminErrorKind.forbidden);
    await expectKind(404, AdminErrorKind.notFound);
    await expectKind(409, AdminErrorKind.conflict);
    await expectKind(422, AdminErrorKind.validation);
    await expectKind(503, AdminErrorKind.unavailable);

    // Un détail métier est conservé pour l'afficher.
    status = 409;
    payload = 'Un passage existe déjà pour ce lieu et cette langue.';
    await expectLater(
      service.listChunks(),
      throwsA(
        isA<AdminException>().having(
          (e) => e.detail,
          'detail',
          'Un passage existe déjà pour ce lieu et cette langue.',
        ),
      ),
    );
  });

  test('backend injoignable : erreur network', () async {
    final service = AdminService(
      baseUrl: 'http://api.test',
      client: MockClient((request) async {
        throw http.ClientException('connexion refusée');
      }),
      tokenProvider: () async => 'jeton',
    );
    await expectLater(
      service.verifyAdmin(),
      throwsA(
        isA<AdminException>().having(
          (e) => e.kind,
          'kind',
          AdminErrorKind.network,
        ),
      ),
    );
  });

  test('passages RAG : filtres, création, édition, suppression', () async {
    final requests = <String>[];
    Map<String, dynamic>? lastBody;
    final chunk = {
      'id': 'chunk-1',
      'place_id': 'jardin-majorelle',
      'place_name_fr': 'Jardin Majorelle',
      'place_name_en': 'Majorelle Garden',
      'city': 'Marrakech',
      'category': 'nature',
      'lang': 'fr',
      'content': 'Un jardin remarquable au cœur de Marrakech.',
      'created_at': '2026-01-01T10:00:00Z',
    };
    final service = AdminService(
      baseUrl: 'http://api.test',
      client: MockClient((request) async {
        requests.add(
          '${request.method} ${request.url.path}?${request.url.query}',
        );
        if (request.method == 'GET') return _json([chunk]);
        if (request.method == 'DELETE') return http.Response('', 204);
        lastBody = jsonDecode(request.body) as Map<String, dynamic>;
        return _json(chunk, request.method == 'POST' ? 201 : 200);
      }),
      tokenProvider: () async => 'jeton',
    );

    final chunks = await service.listChunks(
      placeId: 'jardin-majorelle',
      lang: 'fr',
    );
    expect(chunks.single.placeName(false), 'Jardin Majorelle');
    expect(chunks.single.city, 'Marrakech');
    expect(
      requests.last,
      'GET /admin/chunks?place_id=jardin-majorelle&lang=fr',
    );

    final created = await service.createChunk(
      placeId: 'jardin-majorelle',
      lang: 'fr',
      content: 'Un jardin remarquable au cœur de Marrakech.',
    );
    expect(created.id, 'chunk-1');
    expect(lastBody, {
      'place_id': 'jardin-majorelle',
      'lang': 'fr',
      'content': 'Un jardin remarquable au cœur de Marrakech.',
    });

    await service.updateChunk('chunk-1', 'Texte corrigé et plus précis.');
    expect(requests.last, 'PUT /admin/chunks/chunk-1?');
    expect(lastBody, {'content': 'Texte corrigé et plus précis.'});

    await service.deleteChunk('chunk-1');
    expect(requests.last, 'DELETE /admin/chunks/chunk-1?');
  });

  test('avis : lecture et modération avec le bon corps de requête', () async {
    Map<String, dynamic>? lastBody;
    final review = {
      'id': 'review-1',
      'place_id': 'jardin-majorelle',
      'place_name_fr': 'Jardin Majorelle',
      'place_name_en': 'Majorelle Garden',
      'author_email': 'voyageur@example.test',
      'rating': 4,
      'comment': 'Très belle visite.',
      'created_at': '2026-02-01T10:00:00Z',
      'moderation_status': 'hidden',
      'moderated_by': 'admin-uuid',
      'moderated_at': '2026-02-02T10:00:00Z',
    };
    final service = AdminService(
      baseUrl: 'http://api.test',
      client: MockClient((request) async {
        if (request.method == 'GET') return _json([review]);
        lastBody = jsonDecode(request.body) as Map<String, dynamic>;
        return _json(review);
      }),
      tokenProvider: () async => 'jeton',
    );

    final reviews = await service.listReviews();
    expect(reviews.single.isHidden, isTrue);
    expect(reviews.single.authorEmail, 'voyageur@example.test');
    expect(reviews.single.moderatedBy, 'admin-uuid');

    final updated = await service.moderateReview('review-1', 'visible');
    expect(lastBody, {'status': 'visible'});
    expect(updated.moderationStatus, 'hidden');
  });
}
