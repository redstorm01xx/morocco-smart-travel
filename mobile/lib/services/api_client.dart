import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/app_config.dart';
import '../models/chat_message.dart';
import '../models/place.dart';
import '../models/user_preferences.dart';

/// Client du backend FastAPI (RAG F04, item-based F05, cold-start F06).
/// Toutes les méthodes retournent null en cas d'échec : l'application
/// bascule alors sur son moteur local (mêmes données, même logique de
/// scoring) afin de rester démontrable sans backend démarré.
class ApiClient {
  final String baseUrl;
  final http.Client _client;

  ApiClient({String? baseUrl, http.Client? client})
    : baseUrl = (baseUrl ?? AppConfig.apiBaseUrl).replaceAll(
        RegExp(r'/+$'),
        '',
      ),
      _client = client ?? http.Client();

  Future<bool> health({Duration timeout = const Duration(seconds: 2)}) async {
    try {
      final res = await _client
          .get(Uri.parse('$baseUrl/health'))
          .timeout(timeout);
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<({String answer, List<ChatSource> sources})?> chat({
    required String question,
    String? city,
    required String language,
    required UserPreferences profile,
    List<Map<String, String>> history = const [],
  }) async {
    try {
      final res = await _client
          .post(
            Uri.parse('$baseUrl/chat'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'question': question,
              'city': city,
              'language': language,
              'profile': profile.toApiJson(),
              'history': history,
            }),
          )
          .timeout(const Duration(seconds: 9)); // exigence < 10 s
      if (res.statusCode != 200) return null;
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is! Map<String, dynamic>) return null;
      final sources = ((decoded['sources'] as List?) ?? const [])
          .map((e) => ChatSource.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      return (answer: decoded['answer'] as String? ?? '', sources: sources);
    } catch (_) {
      return null;
    }
  }

  Future<List<Place>?> similar(String placeId, List<Place> catalog) async {
    try {
      final res = await _client
          .get(Uri.parse('$baseUrl/places/$placeId/similar?top_k=5&lang=fr'))
          .timeout(const Duration(seconds: 4));
      if (res.statusCode != 200) return null;
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is! Map<String, dynamic>) return null;
      final byId = {for (final p in catalog) p.id: p};
      final out = <Place>[];
      for (final item in ((decoded['similar'] as List?) ?? const [])) {
        final map = Map<String, dynamic>.from(item as Map);
        final id = map['id']?.toString();
        if (id != null && byId.containsKey(id)) out.add(byId[id]!);
      }
      return out.isEmpty ? null : out;
    } catch (_) {
      return null;
    }
  }
}
