import 'package:flutter_test/flutter_test.dart';
import 'package:morocco_smart_travel/models/place.dart';
import 'package:morocco_smart_travel/models/user_preferences.dart';
import 'package:morocco_smart_travel/services/chat_intent_engine.dart';
import 'package:morocco_smart_travel/services/recommendation_service.dart';

Place _place({
  required String id,
  required String city,
  required String category,
  String descriptionFr = 'Jardin et médina à visiter.',
  List<String> tags = const [],
}) {
  return Place(
    id: id,
    nameFr: 'Lieu $id',
    nameEn: 'Place $id',
    city: city,
    category: category,
    descriptionFr: 'Description du lieu $id. $descriptionFr',
    descriptionEn: 'Description of place $id.',
    hoursFr: 'Tous les jours 9h-18h',
    hoursEn: 'Daily 9am-6pm',
    priceFr: 'Gratuit',
    priceEn: 'Free',
    priceLevel: 0,
    addressFr: city,
    addressEn: city,
    rating: 4.5,
    reviewsCount: 100,
    tags: tags,
  );
}

void main() {
  final catalog = [
    _place(
      id: 'a',
      city: 'Agadir',
      category: 'plage',
      descriptionFr: 'Grande plage de sable et corniche.',
      tags: ['mer', 'soleil'],
    ),
    _place(id: 'b', city: 'Fès', category: 'culture', tags: ['medina']),
  ];
  const frProfile = UserPreferences();
  const enProfile = UserPreferences(language: 'en');

  group('ChatIntentEngine — intentions', () {
    test('« Bonjour » est une salutation sans lieu ni source', () {
      final analysis = ChatIntentEngine.analyseTurn('Bonjour');
      expect(analysis.intent, 'greeting');
      expect(analysis.reply, contains('Bonjour'));
      expect(analysis.retrievalQuery, isNull);

      final answer = RecommendationService.localChatAnswer(
        question: 'Bonjour',
        places: catalog,
        profile: frProfile,
      );
      expect(answer.sources, isEmpty);
      expect(answer.answer, contains('Bonjour'));
      expect(answer.answer, isNot(contains('Lieu a')));
      expect(answer.answer, isNot(contains('[1]')));
    });

    test('la langue choisie est préservée pour une salutation', () {
      expect(
        ChatIntentEngine.analyseTurn('Hello', lang: 'fr').reply,
        contains('Bonjour'),
      );
      expect(
        ChatIntentEngine.analyseTurn('Bonjour', lang: 'en').reply,
        contains('Hello'),
      );
    });

    test('« je m\'appelle Rayane » puis « comment je m\'appelle ? »', () {
      final intro = ChatIntentEngine.analyseTurn("je m'appelle Rayane");
      expect(intro.intent, 'introduction');
      expect(intro.reply, contains('Rayane'));
      expect(intro.knownName, 'Rayane');

      final history = <Map<String, String>>[
        {'role': 'user', 'content': "je m'appelle Rayane"},
        {'role': 'assistant', 'content': intro.reply!},
      ];
      final recall = ChatIntentEngine.analyseTurn(
        'comment je m\'appelle ?',
        history: history,
      );
      expect(recall.intent, 'name_recall');
      expect(recall.reply, contains('Rayane'));
      expect(recall.retrievalQuery, isNull);

      // Le repli local suit le même parcours, sans citer de lieu.
      final localIntro = RecommendationService.localChatAnswer(
        question: "je m'appelle Rayane",
        places: catalog,
        profile: frProfile,
      );
      expect(localIntro.sources, isEmpty);
      expect(localIntro.answer, contains('Rayane'));
      final localRecall = RecommendationService.localChatAnswer(
        question: "comment je m'appelle ?",
        places: catalog,
        profile: frProfile,
        history: history,
      );
      expect(localRecall.sources, isEmpty);
      expect(localRecall.answer, contains('Rayane'));
    });

    test('aucun prénom inventé sans présentation de l\'utilisateur', () {
      final recall = ChatIntentEngine.analyseTurn('comment je m\'appelle ?');
      expect(recall.intent, 'name_recall');
      expect(recall.knownName, isNull);
      expect(recall.reply, contains('Je ne connais pas'));
      // Un prénom présent seulement dans un message assistant n\'est pas
      // attribué à l\'utilisateur.
      final fromAssistant = ChatIntentEngine.analyseTurn(
        'comment je m\'appelle ?',
        history: const [
          {'role': 'assistant', 'content': 'Bonjour Thomas !'},
        ],
      );
      expect(fromAssistant.knownName, isNull);
    });

    test('une question hors périmètre ne déclenche aucun lieu', () {
      for (final question in [
        'Quelle est la capitale de l\'Australie ?',
        'raconte-moi une blague',
        '2 + 2 ?',
      ]) {
        final analysis = ChatIntentEngine.analyseTurn(question);
        expect(analysis.intent, 'out_of_scope', reason: question);
        final answer = RecommendationService.localChatAnswer(
          question: question,
          places: catalog,
          profile: frProfile,
        );
        expect(answer.sources, isEmpty, reason: question);
        expect(answer.answer, isNot(contains('[1]')), reason: question);
      }
    });

    test('« je suis à Marrakech » n\'est pas un prénom', () {
      final analysis = ChatIntentEngine.analyseTurn('je suis à Marrakech');
      expect(analysis.intent, 'tourism');
      expect(analysis.knownName, isNull);
    });

    test(
      'suivi touristique : la ville de la question précédente est reprise',
      () {
        final history = <Map<String, String>>[
          {'role': 'user', 'content': 'Une plage à Agadir ?'},
          {'role': 'assistant', 'content': 'Voici une plage [1].'},
        ];
        final analysis = ChatIntentEngine.analyseTurn(
          'Et les horaires ?',
          history: history,
        );
        expect(analysis.intent, 'tourism');
        expect(analysis.followUp, isTrue);
        expect(analysis.fallbackCity, 'Agadir');
        expect(analysis.retrievalQuery, contains('Une plage à Agadir'));

        final answer = RecommendationService.localChatAnswer(
          question: 'Et les horaires ?',
          places: catalog,
          profile: frProfile,
          history: history,
        );
        expect(answer.sources, isNotEmpty);
        expect(answer.sources.first.placeId, 'a');
        expect(answer.answer, contains('[1]'));
      },
    );

    test('suivi sans lieu pertinent : réponse honnête, aucune source', () {
      final history = <Map<String, String>>[
        {'role': 'user', 'content': 'Une plage à Agadir ?'},
        {'role': 'assistant', 'content': 'Voici une plage [1].'},
      ];
      final answer = RecommendationService.localChatAnswer(
        question: 'Et les horaires ?',
        places: [catalog[1]], // aucun lieu à Agadir
        profile: frProfile,
        history: history,
      );
      expect(answer.sources, isEmpty);
      expect(answer.answer, isNot(contains('[1]')));
      expect(answer.answer, contains('pas trouvé'));
    });

    test('réponse EN : la langue anglaise est respectée', () {
      final answer = RecommendationService.localChatAnswer(
        question: 'Show me a beach in Agadir',
        places: catalog,
        profile: enProfile,
      );
      expect(answer.sources, isNotEmpty);
      expect(answer.answer, contains('Based on the guide'));
      expect(answer.answer, contains('Practical info'));
    });

    test('détection des villes : alias et plusieurs villes', () {
      expect(
        ChatIntentEngine.mentionedCities('Que faire à Marrakech et à Fès ?'),
        ['Marrakech', 'Fès'],
      );
      expect(
        ChatIntentEngine.mentionedCities('Things to do in Fez and Marrakesh'),
        ['Fès', 'Marrakech'],
      );
      expect(ChatIntentEngine.detectCity('Marrakesh, jardins et palais'),
          'Marrakech');
      expect(ChatIntentEngine.detectCity('Marrakech ou Marrakesh ?'),
          'Marrakech');
      expect(ChatIntentEngine.detectCity('Marrakech et Fès'), isNull);
    });

    test('la ville de la question prime sur la puce sélectionnée', () {
      final answer = RecommendationService.localChatAnswer(
        question: 'Une plage à Agadir ?',
        places: catalog,
        profile: frProfile,
        city: 'Fès',
      );
      expect(answer.sources, isNotEmpty);
      expect(answer.sources.every((s) => s.city == 'Agadir'), isTrue);
      expect(answer.answer, isNot(contains('(Fès)')));

      final analysis = ChatIntentEngine.analyseTurn(
        'Et à Agadir ?',
        history: const [
          {'role': 'user', 'content': 'Que visiter à Fès ?'},
          {'role': 'assistant', 'content': 'Voici des lieux à Fès [1].'},
        ],
      );
      expect(analysis.followUp, isFalse);
      expect(analysis.fallbackCity, 'Agadir');
      expect(analysis.retrievalQuery, isNot(contains('Fès')));
    });

    test('plusieurs villes dans la question désactivent le filtre de puce', () {
      final answer = RecommendationService.localChatAnswer(
        question: 'Que visiter à Fès et à Agadir ?',
        places: catalog,
        profile: frProfile,
        city: 'Fès',
      );
      expect({for (final s in answer.sources) s.city}, {'Fès', 'Agadir'});
    });

    test('suivi : un message conversationnel n\'est jamais un suivi', () {
      final history = <Map<String, String>>[
        {'role': 'user', 'content': 'Une plage à Agadir ?'},
        {'role': 'assistant', 'content': 'Voici une plage [1].'},
      ];
      final thanks = ChatIntentEngine.analyseTurn(
        'merci beaucoup',
        history: history,
      );
      expect(thanks.intent, 'thanks');
      expect(thanks.retrievalQuery, isNull);
    });
  });

  group('ChatIntentEngine — historique', () {
    test('trimHistory borne, ordonne et filtre les rôles', () {
      final trimmed = ChatIntentEngine.trimHistory([
        {'role': 'system', 'content': 'ignore'},
        {'role': 'assistant', 'content': 'orphelin'},
        {'role': 'user', 'content': 'premier'},
        {'role': 'assistant', 'content': 'réponse'},
        {'role': 'user', 'content': '   '},
        {'role': 'user', 'content': 'bonjour    à   tous'},
      ], maxMessages: 3);
      expect(trimmed, [
        {'role': 'user', 'content': 'premier'},
        {'role': 'assistant', 'content': 'réponse'},
        {'role': 'user', 'content': 'bonjour à tous'},
      ]);
    });

    test('trimHistory tronque les messages trop longs', () {
      final long = 'a' * 120;
      final trimmed = ChatIntentEngine.trimHistory([
        {'role': 'user', 'content': long},
      ], maxChars: 50);
      expect(trimmed.single['content']!.length, 50);
      expect(trimmed.single['content']!.endsWith('…'), isTrue);
    });

    test('trimHistory respecte le budget total de caractères', () {
      final trimmed = ChatIntentEngine.trimHistory([
        {'role': 'user', 'content': 'a' * 40},
        {'role': 'assistant', 'content': 'b' * 40},
        {'role': 'user', 'content': 'c' * 40},
        {'role': 'assistant', 'content': 'd' * 40},
      ], totalChars: 90);
      expect(trimmed.first['role'], 'user');
      final total = trimmed.fold<int>(
        0,
        (sum, turn) => sum + turn['content']!.length,
      );
      expect(total, lessThanOrEqualTo(90));
      expect(trimmed.last['content'], 'd' * 40);
    });
  });
}
