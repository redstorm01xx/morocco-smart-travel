/// Détection d'intention et logique conversationnelle de l'assistant.
///
/// Miroir Dart de `backend/app/conversation.py` : mêmes intentions, mêmes
/// listes de mots, mêmes règles d'historique, afin que le repli local
/// (backend injoignable) se comporte exactement comme le backend. Toute
/// évolution des règles doit être reportée dans les deux fichiers et couverte
/// par les tests des deux côtés.
///
/// Intentions reconnues : salutations, « comment ça va », remerciements,
/// au revoir, présentation (« je m'appelle Rayane »), rappel du prénom
/// (« comment je m'appelle ? »), présentation de l'assistant, question
/// touristique (RAG) y compris un suivi court, et hors périmètre (aucune
/// recherche, réponse honnête sans source).
class ChatIntentEngine {
  ChatIntentEngine._();

  static const int maxHistoryMessages = 10;
  static const int maxHistoryChars = 800;
  static const int totalHistoryChars = 4000;

  // ------------------------------------------------------------------ texte
  static const Map<String, String> _foldings = {
    'à': 'a',
    'á': 'a',
    'â': 'a',
    'ã': 'a',
    'ä': 'a',
    'å': 'a',
    'ā': 'a',
    'ă': 'a',
    'ą': 'a',
    'ç': 'c',
    'ć': 'c',
    'ĉ': 'c',
    'ċ': 'c',
    'č': 'c',
    'ď': 'd',
    'đ': 'd',
    'è': 'e',
    'é': 'e',
    'ê': 'e',
    'ë': 'e',
    'ē': 'e',
    'ĕ': 'e',
    'ė': 'e',
    'ę': 'e',
    'ě': 'e',
    'ĝ': 'g',
    'ğ': 'g',
    'ġ': 'g',
    'ģ': 'g',
    'ĥ': 'h',
    'ħ': 'h',
    'ì': 'i',
    'í': 'i',
    'î': 'i',
    'ï': 'i',
    'ĩ': 'i',
    'ī': 'i',
    'ĭ': 'i',
    'į': 'i',
    'ı': 'i',
    'ĵ': 'j',
    'ķ': 'k',
    'ĺ': 'l',
    'ļ': 'l',
    'ľ': 'l',
    'ł': 'l',
    'ñ': 'n',
    'ń': 'n',
    'ņ': 'n',
    'ň': 'n',
    'ò': 'o',
    'ó': 'o',
    'ô': 'o',
    'õ': 'o',
    'ö': 'o',
    'ø': 'o',
    'ō': 'o',
    'ŏ': 'o',
    'ő': 'o',
    'ŕ': 'r',
    'ŗ': 'r',
    'ř': 'r',
    'ś': 's',
    'ŝ': 's',
    'ş': 's',
    'š': 's',
    'ß': 'ss',
    'ţ': 't',
    'ť': 't',
    'ŧ': 't',
    'ù': 'u',
    'ú': 'u',
    'û': 'u',
    'ü': 'u',
    'ũ': 'u',
    'ū': 'u',
    'ŭ': 'u',
    'ů': 'u',
    'ű': 'u',
    'ų': 'u',
    'ŵ': 'w',
    'ý': 'y',
    'ÿ': 'y',
    'ŷ': 'y',
    'ź': 'z',
    'ż': 'z',
    'ž': 'z',
    'œ': 'oe',
    'æ': 'ae',
  };

  static String _apostrophes(String text) =>
      text.replaceAll('’', "'").replaceAll('‘', "'").replaceAll('ʼ', "'");

  /// Minuscules, apostrophes ASCII, sans accents (pour la détection).
  static String normalize(String text) {
    final lower = _apostrophes(text).toLowerCase();
    final buffer = StringBuffer();
    for (final ch in lower.split('')) {
      buffer.write(_foldings[ch] ?? ch);
    }
    return buffer.toString();
  }

  static String _collapseSpaces(String text) => text
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .join(' ');

  /// Forme normalisée sans ponctuation, utilisée pour comparer aux listes.
  static String phrase(String text) {
    var clean = normalize(text);
    clean = clean.replaceAll(RegExp(r'[!?.,;:…"«»()\[\]{}]+'), ' ');
    clean = clean.replaceAll(RegExp(r'[-–—]+'), ' ');
    return _collapseSpaces(clean);
  }

  // ---------------------------------------------------------------- prénoms
  static const String _nameToken =
      r"[A-Za-zÀ-ÖØ-öø-ÿŒœŸ]+(?:['-][A-Za-zÀ-ÖØ-öø-ÿŒœŸ]+)*";

  static final RegExp _explicitIntroRe = RegExp(
    "(?:^|[\\s,;:.\\-])(?:je\\s+m'appelle|moi\\s+c'est|mon\\s+(?:nom|pr[eé]nom)\\s+est|"
    "je\\s+me\\s+nomme|on\\s+m'appelle|my\\s+name\\s+is|my\\s+name's|"
    "you\\s+can\\s+call\\s+me|call\\s+me)\\s+($_nameToken)(?=\$|[\\s,;:.!?])",
    caseSensitive: false,
  );

  static final RegExp _suisRe = RegExp(
    r"^(?:je\s+suis|i\s+am|i'm)\s+(" + _nameToken + r")$",
    caseSensitive: false,
  );

  /// Mots qui suivent souvent « je suis / I am » sans être un prénom.
  static const Set<String> _suisBlocklist = {
    // français
    'a', 'au', 'aux', 'en', 'dans', 'sur', 'de', 'du', 'des', 'le', 'la',
    'les', 'un', 'une', 'l', 'd', 'ici', 'perdu', 'perdue', 'desole',
    'desolee', 'interesse', 'interessee', 'pret', 'prete', 'marocain',
    'marocaine', 'francais', 'francaise', 'touriste', 'etudiant', 'etudiante',
    'content', 'contente', 'heureux', 'heureuse', 'fatigue', 'fatiguee',
    'stresse', 'stressee', 'curieux', 'curieuse', 'passionne', 'passionnee',
    'debutant', 'debutante', 'solo', 'seul', 'seule', 'accompagne',
    'accompagnee', 'bloque', 'bloquee', 'paume', 'paumee', 'maroc', 'fes',
    'rabat', 'agadir', 'tanger', 'casablanca', 'marrakech',
    // anglais
    'an', 'the', 'in', 'at', 'on', 'from', 'to', 'here', 'there', 'lost',
    'sorry', 'fine', 'good', 'ok', 'okay', 'well', 'great', 'tired', 'happy',
    'excited', 'ready', 'curious', 'interested', 'looking', 'going',
    'travelling', 'traveling', 'visiting', 'staying', 'tourist', 'moroccan',
    'english', 'french', 'student', 'alone', 'new', 'beginner', 'busy',
    'hungry', 'thirsty', 'done', 'back', 'morocco', 'fez',
  };
  static const Set<String> _explicitBlocklist = {
    'pas',
    'not',
    'un',
    'une',
    'a',
    'an',
    'the',
    'le',
    'la',
    'les',
  };

  static String _capitalizeName(String raw) {
    var value = raw.replaceAll(RegExp(r'''^[\s'"]+|[\s'"]+$'''), '');
    for (final sep in const ['-', "'"]) {
      value = value
          .split(sep)
          .map(
            (part) => part.isEmpty
                ? part
                : '${part.substring(0, 1).toUpperCase()}${part.substring(1).toLowerCase()}',
          )
          .join(sep);
    }
    return value;
  }

  static bool _plausibleName(String raw, {required bool explicit}) {
    if (raw.isEmpty || raw.length > 40 || raw.length < 2) return false;
    final key = normalize(raw);
    if (key.isEmpty) return false;
    if (explicit) return !_explicitBlocklist.contains(key);
    return !_suisBlocklist.contains(key);
  }

  /// Extrait un prénom d'une présentation explicite en FR ou EN.
  ///
  /// « je m'appelle Rayane », « mon nom est Rayane », « my name is Rayane »
  /// sont reconnus où qu'ils soient dans la phrase. « je suis / I am X »
  /// n'est retenu que si toute la phrase est cette présentation et que X
  /// n'est pas un mot courant (pour ne pas confondre « je suis à Marrakech »
  /// avec un prénom).
  static String? findIntroducedName(String text) {
    final cleaned = _apostrophes(text).trim();
    if (cleaned.isEmpty) return null;
    final explicit = _explicitIntroRe.firstMatch(cleaned);
    if (explicit != null) {
      final candidate = explicit.group(1)!;
      return _plausibleName(candidate, explicit: true)
          ? _capitalizeName(candidate)
          : null;
    }
    final collapsed = _collapseSpaces(cleaned);
    final core = collapsed.replaceAll(
      RegExp(r'^[\s!?.,;:…]+|[\s!?.,;:…]+$'),
      '',
    );
    final match = _suisRe.firstMatch(core);
    if (match != null) {
      final candidate = match.group(1)!;
      return _plausibleName(candidate, explicit: false)
          ? _capitalizeName(candidate)
          : null;
    }
    return null;
  }

  /// Prénom le plus récent explicitement donné par l'utilisateur.
  ///
  /// Le prénom n'est jamais déduit du profil ni inventé : seule la parole de
  /// l'utilisateur (message courant ou historique `user`) est consultée.
  static String? recallName(
    List<Map<String, String>> history, [
    String? current,
  ]) {
    final candidates = <String>[];
    if (current != null && current.isNotEmpty) candidates.add(current);
    for (final turn in history.reversed) {
      if (turn['role'] == 'user') {
        candidates.add(turn['content'] ?? '');
      }
    }
    for (final text in candidates) {
      final name = findIntroducedName(text);
      if (name != null) return name;
    }
    return null;
  }

  // ------------------------------------------------------------- historique
  /// Historique récent borné, ordonné du plus ancien au plus récent.
  ///
  /// - seuls les rôles `user` et `assistant` sont conservés ;
  /// - chaque message est tronqué à `maxChars` caractères ;
  /// - on garde au plus `maxMessages` messages et `totalChars` au total ;
  /// - un message assistant orphelin en tête est retiré.
  static List<Map<String, String>> trimHistory(
    List<Map<String, String>>? history, {
    int maxMessages = maxHistoryMessages,
    int maxChars = maxHistoryChars,
    int totalChars = totalHistoryChars,
  }) {
    final items = <Map<String, String>>[];
    for (final turn in history ?? const <Map<String, String>>[]) {
      final role = turn['role'] ?? '';
      if (role != 'user' && role != 'assistant') continue;
      var content = _collapseSpaces(turn['content'] ?? '');
      if (content.isEmpty) continue;
      if (content.length > maxChars) {
        var prefix = content.substring(0, maxChars - 1);
        prefix = prefix.replaceAll(RegExp(r'\s+$'), '');
        content = '$prefix…';
      }
      items.add({'role': role, 'content': content});
    }

    final trimmed = items.length > maxMessages
        ? items.sublist(items.length - maxMessages)
        : List<Map<String, String>>.of(items);
    while (trimmed.isNotEmpty && trimmed.first['role'] != 'user') {
      trimmed.removeAt(0);
    }
    int total() =>
        trimmed.fold(0, (sum, item) => sum + (item['content']?.length ?? 0));
    while (trimmed.length > 1 && total() > totalChars) {
      trimmed.removeAt(0);
      while (trimmed.isNotEmpty && trimmed.first['role'] != 'user') {
        trimmed.removeAt(0);
      }
    }
    return trimmed;
  }

  // --------------------------------------------------------------- tourisme
  static const Map<String, List<String>> _cityAliases = {
    'Casablanca': ['casablanca'],
    'Marrakech': ['marrakech', 'marrakesh'],
    'Tanger': ['tanger', 'tangier'],
    'Fès': ['fes', 'fez'],
    'Rabat': ['rabat'],
    'Agadir': ['agadir'],
  };

  static final RegExp _cityRe = RegExp(
    r'\b(' +
        _cityAliases.values
            .expand((aliases) => aliases)
            .map((alias) => RegExp.escape(alias))
            .join('|') +
        r')\b',
  );

  static const List<String> tourismKeywords = [
    // Maroc et villes couvertes
    'maroc', 'morocco', 'marocain', 'marocaine', 'moroccan',
    'casablanca', 'marrakech', 'marrakesh', 'tanger', 'tangier', 'fes',
    'fez', 'rabat', 'agadir',
    // autres destinations marocaines fréquentes
    'chefchaouen', 'essaouira', 'meknes', 'volubilis', 'merzouga', 'sahara',
    'atlas', 'ouarzazate', 'taghazout', 'ifrane', 'dakhla', 'todra', 'dades',
    'ait ben haddou', 'jemaa', 'koutoubia', 'majorelle', 'bahia', 'agdal',
    'palmeraie', 'spartel', 'hercule', 'habous',
    // lieux et patrimoine
    'lieu', 'lieux', 'endroit', 'endroits', 'site', 'sites', 'monument',
    'monuments', 'musee', 'musees', 'museum', 'museums', 'medina', 'medinas',
    'kasbah', 'kasbahs', 'palais', 'palace', 'jardin', 'jardins', 'garden',
    'gardens', 'plage', 'plages', 'beach', 'beaches', 'souk', 'souks',
    'marche', 'marches', 'market', 'markets', 'mosquee', 'mosque',
    'cathedrale', 'cathedral', 'tombeau', 'tombeaux', 'ruine', 'ruines',
    'rempart', 'remparts', 'corniche', 'port', 'vallee', 'montagne',
    'montagnes', 'desert', 'oasis', 'cascade', 'cascades', 'grotte',
    'grottes', 'phare', 'parc', 'parcs', 'quartier', 'quartiers',
    // thématiques / catégories
    'culture', 'culturel', 'culturelle', 'culturels', 'patrimoine',
    'histoire', 'historique', 'historiques', 'nature', 'gastronomie',
    'gastronomique', 'cuisine', 'restaurant', 'restaurants', 'cafe', 'cafes',
    'artisanat', 'artisan', 'artisans', 'shopping', 'achat', 'achats', 'mer',
    'surf', 'aventure', 'randonnee', 'randonnees', 'hiking', 'trek',
    'detente', 'famille', 'enfants', 'kids', 'couple', 'amis', 'friends',
    'romantique',
    // actions / séjour
    'visiter', 'visite', 'visites', 'visit', 'visits', 'visiting', 'voir',
    'decouvrir', 'discover', 'explorer', 'exploration', 'tourisme',
    'touriste', 'touristes', 'tourist', 'tourists', 'touristique',
    'touristiques', 'voyage', 'voyages', 'trip', 'trips', 'travel', 'sejour',
    'sejours', 'stay', 'itineraire', 'itineraires', 'itinerary', 'excursion',
    'excursions', 'activite', 'activites', 'activity', 'activities',
    'que faire', 'quoi faire', 'ou aller', 'ou manger', 'ou dormir',
    'ou sortir', 'ou visiter', 'ou voir', 'ou se baigner', 'quoi visiter',
    'quoi voir', 'que visiter', 'que voir', 'what to do', 'what to see',
    'what to visit', 'where to go', 'where to eat', 'where to stay',
    'things to do', 'must see', 'must-see',
    // informations pratiques
    'horaire', 'horaires', 'hours', 'opening', 'ouvert', 'ouverte',
    'ouverts', 'ouvertes', 'open', 'ferme', 'fermee', 'closed', 'prix',
    'tarif', 'tarifs', 'price', 'prices', 'cout', 'coute', 'coutent', 'cost',
    'combien', 'gratuit', 'gratuite', 'free', 'entree', 'entrees',
    'admission', 'ticket', 'tickets', 'billet', 'billets', 'reservation',
    'reservations', 'booking', 'adresse', 'address', 'acces', 'accessible',
    'transport', 'bus', 'taxi', 'train', 'aeroport', 'airport', 'gare',
    'station', 'parking', 'meteo', 'climat', 'saison', 'saisons', 'duree',
    'guide', 'guidee', 'conseil', 'conseils', 'recommande', 'recommandes',
    'recommandation', 'recommandations', 'suggestion', 'suggestions', 'idee',
    'idees', 'programme', 'planning', 'budget', 'hebergement', 'hotel',
    'hotels', 'riad', 'riads', 'auberge', 'auberges', 'dormir', 'sleep',
    'manger', 'eat', 'diner', 'dejeuner', 'petit dejeuner', 'boire', 'hammam',
    'spa', 'spectacle', 'festival', 'evenement', 'souvenir', 'souvenirs',
    'photo', 'photos', 'photographie', 'panorama', 'vue', 'vues',
    'coucher du soleil', 'sunset', 'sunrise', 'lever du soleil', 'balade',
    'promenade', 'promenades', 'velo', 'quad', 'cheval', 'chameau', 'bateau',
    'plongee', 'peche', 'kitesurf', 'golf', 'meilleur', 'meilleurs',
    'meilleure', 'meilleures', 'incontournable', 'incontournables', 'typique',
    'traditionnel', 'traditionnelle', 'pas cher', 'abordable', 'luxe',
    'bon plan', 'bons plans', 'quelle heure', 'a quelle heure', 'comment aller',
    'how to get', 'is it open', 'how much', 'do i need', 'worth it',
    'best place', 'best places', 'hidden gem', 'hidden gems',
  ];

  static final RegExp _contextHintRe = RegExp(
    r'\b(?:horaires?|hours|opening|prix|tarifs?|prices?|cout|coutent?|coute|cost|'
    r'plus de details|plus de precisions|details?|precise|precisions?|developpe|davantage|'
    r'tell me more|more details?|more info|elaborate|explain|pourquoi|why|quand|when|'
    r'quelle heure|combien|how much|how many|lequel|laquelle|lesquels|which one|'
    r'what about|how about)\b',
  );

  static final RegExp _followupStartRe = RegExp(
    r'^(?:et|and|what about|how about|et pour|et si|alors|so)\b',
  );

  /// Villes couvertes citées dans le texte, dans leur ordre d'apparition.
  /// Les alias d'une même ville (« Marrakech » / « Marrakesh », « Fès » /
  /// « Fez ») sont rabattus sur le nom canonique et dédupliqués.
  static List<String> mentionedCities(String text) {
    final cities = <String>[];
    for (final match in _cityRe.allMatches(phrase(text))) {
      final alias = match.group(1)!;
      for (final entry in _cityAliases.entries) {
        if (entry.value.contains(alias)) {
          if (!cities.contains(entry.key)) cities.add(entry.key);
          break;
        }
      }
    }
    return cities;
  }

  /// Ville couverte explicitement citée dans le texte (une seule).
  static String? detectCity(String text) {
    final cities = mentionedCities(text);
    return cities.length == 1 ? cities.first : null;
  }

  static bool isTourismText(String text) {
    final ph = phrase(text);
    final padded = ' $ph ';
    for (final keyword in tourismKeywords) {
      if (padded.contains(' $keyword ')) return true;
    }
    return false;
  }

  static bool _isFollowUpPhrase(String ph) =>
      _followupStartRe.hasMatch(ph) || _contextHintRe.hasMatch(ph);

  // ------------------------------------------------------------- intentions
  static final RegExp _nameRecallRe = RegExp(
    r"\b(?:comment (?:je|tu) m'appelles?|comment je me nomme|"
    r"quel est mon (?:nom|prenom)|c'est quoi mon (?:nom|prenom)|"
    r"tu te (?:souviens|rappelles) de mon (?:nom|prenom)|"
    r"tu (?:connais|sais) mon (?:nom|prenom)|tu te souviens de moi|qui suis je|"
    r"what(?:'s| is) my name|who am i|do you (?:remember|know) my name|"
    r"remember my name)\b",
  );

  static const Set<String> _assistantInfo = {
    'qui es tu',
    'tu es qui',
    'qui etes vous',
    'vous etes qui',
    'que peux tu faire',
    'que sais tu faire',
    'que fais tu',
    'a quoi sers tu',
    'tu sers a quoi',
    "tu peux m'aider",
    "peux tu m'aider",
    'what can you do',
    'who are you',
    'what are you',
    'how can you help',
    'what do you do',
    'can you help me',
    'help',
    'aide',
    'aide moi',
  };

  static final RegExp _howAreYouRe = RegExp(
    r"^(?:(?:bonjour|bonsoir|salut|coucou|hello|hi|hey) )?"
    r"(?:comment ca va|comment vas tu|comment tu vas|comment allez vous|"
    r"comment va tu|ca va|ca va bien|tu vas bien|vous allez bien|la forme|"
    r"et toi|et vous|how are you|how are you doing|how's it going|"
    r"how is it going|how do you do|how are things|and you|what about you|"
    r"how about you)$",
  );

  static final RegExp _greetingRe = RegExp(
    r'^(?:bonjour|bonsoir|salut|coucou|salam|salam alaykoum|assalam alaykoum|'
    r'assalamou alaykoum|hello|hi|hey|good morning|good afternoon|good evening|'
    r'morning|greetings)'
    r'(?: (?:a tous|a vous|a toutes|tout le monde|there|everyone|everybody))*$',
  );

  static final RegExp _thanksRe = RegExp(
    r'^(?:merci|mille mercis|thanks|thank you|thx)\b',
  );
  static final RegExp _goodbyeRe = RegExp(
    r'^(?:au revoir|a bientot|a plus|a la prochaine|bye|goodbye|good bye|'
    r'see you(?: soon)?|take care|bonne journee|bonne soiree|bonne nuit|'
    r'good night|have a nice day)\b',
  );

  static String _reply(String intent, String lang, [String? name]) {
    final en = lang == 'en';
    final hasName = name != null && name.isNotEmpty;
    switch (intent) {
      case 'greeting':
        if (en) {
          return hasName
              ? 'Hello $name! How can I help you today?'
              : 'Hello! How can I help you today?';
        }
        return hasName
            ? 'Bonjour $name ! Que puis-je faire pour vous aujourd\'hui ?'
            : 'Bonjour ! Que puis-je faire pour vous aujourd\'hui ?';
      case 'how_are_you':
        final who = hasName ? ', $name' : '';
        if (en) {
          return 'I\'m doing well, thank you$who! '
              'What would you like to discover in Morocco?';
        }
        return 'Je vais bien, merci$who ! Qu\'aimeriez-vous découvrir au Maroc ?';
      case 'introduction':
        if (en) {
          return 'Nice to meet you, $name! Welcome. Would you like to explore '
              'a city or plan a trip to Morocco?';
        }
        return 'Enchanté, $name ! Bienvenue. Souhaitez-vous découvrir une ville '
            'en particulier ou préparer un voyage au Maroc ?';
      case 'name_recall':
        if (hasName) {
          return en ? 'Your name is $name.' : 'Vous vous appelez $name.';
        }
        if (en) {
          return 'I don\'t know your name yet — you haven\'t told me. For '
              'example, say "My name is ...".';
        }
        return 'Je ne connais pas encore votre prénom : vous ne me l\'avez pas '
            'encore dit. Dites-moi par exemple « Je m\'appelle … ».';
      case 'assistant_info':
        if (en) {
          return 'I am your travel assistant for Morocco. I can help you '
              'discover places and cities, their opening hours, prices and '
              'practical tips from our document base, with cited sources.';
        }
        return 'Je suis votre assistant touristique pour le Maroc. Je peux '
            'vous aider à découvrir des lieux et des villes, leurs horaires, '
            'tarifs et conseils pratiques à partir de notre base documentaire, '
            'avec les sources citées.';
      case 'thanks':
        final who = hasName ? ', $name' : '';
        if (en) {
          return 'You\'re welcome$who! Would you like ideas for a city or an '
              'activity?';
        }
        return 'Avec plaisir$who ! Vous cherchez des idées pour une ville ou '
            'une activité ?';
      case 'goodbye':
        final who = hasName ? ', $name' : '';
        if (en) {
          return 'Goodbye$who! I\'ll be here if you have any question about '
              'Morocco.';
        }
        return 'À bientôt$who ! Je serai là si vous avez une question sur le '
            'Maroc.';
      default:
        return noSourceReply(en);
    }
  }

  /// Réponse honnête quand aucune information fiable n'est trouvée (ou que la
  /// question sort du périmètre touristique du Maroc).
  static String noSourceReply(bool en) {
    if (en) {
      return 'I couldn\'t find reliable information about this in the document '
          'base. I\'m a travel assistant specialising in Morocco: try asking '
          'about a specific place or city (Marrakech, Fès, Agadir…).';
    }
    return 'Je n\'ai pas trouvé d\'information fiable sur ce point dans la '
        'base documentaire. Je suis un assistant touristique spécialisé sur '
        'le Maroc : essayez de demander un lieu ou une ville précise '
        '(Marrakech, Fès, Agadir…).';
  }

  /// Dernier message utilisateur de l'historique s'il portait sur le tourisme.
  static String? previousTourismQuestion(List<Map<String, String>>? history) {
    for (final turn in (history ?? const <Map<String, String>>[]).reversed) {
      if (turn['role'] == 'user') {
        final content = turn['content'] ?? '';
        return isTourismText(content) ? content : null;
      }
    }
    return null;
  }

  static bool _needsHistoryContext(
    String question,
    List<Map<String, String>>? history,
  ) {
    final previous = previousTourismQuestion(history);
    if (previous == null) return false;
    final ph = phrase(question);
    // Une question qui nomme une ville est autonome : elle ne doit pas
    // hériter du contexte (et donc d'une autre ville) du tour précédent.
    if (mentionedCities(question).isNotEmpty) return false;
    if (_isFollowUpPhrase(ph)) return true;
    final tokens = ph.isEmpty ? const <String>[] : ph.split(' ');
    return tokens.length <= 4;
  }

  /// Requête RAG : la question courante, complétée par le contexte si suivi.
  static String buildRetrievalQuery(
    String question,
    List<Map<String, String>>? history,
  ) {
    final current = _collapseSpaces(question);
    final previous = previousTourismQuestion(history);
    if (previous != null && _needsHistoryContext(question, history)) {
      final combined = '$current ${_collapseSpaces(previous)}';
      return combined.length > 600 ? combined.substring(0, 600) : combined;
    }
    return current;
  }

  /// Classe le tour courant et produit une réponse directe hors RAG.
  static TurnAnalysis analyseTurn(
    String question, {
    List<Map<String, String>> history = const [],
    String lang = 'fr',
  }) {
    final language = lang == 'en' ? 'en' : 'fr';
    final turns = history;
    final raw = question.trim();
    final ph = phrase(raw);
    final currentIntro = findIntroducedName(raw);
    final priorName = recallName(turns);
    final knownName = currentIntro ?? priorName;
    final tourismSignal = isTourismText(ph);

    if (ph.isNotEmpty && _nameRecallRe.hasMatch(ph)) {
      return TurnAnalysis(
        'name_recall',
        reply: _reply('name_recall', language, priorName),
        knownName: knownName,
      );
    }

    if (_assistantInfo.contains(ph)) {
      return TurnAnalysis(
        'assistant_info',
        reply: _reply('assistant_info', language, knownName),
        knownName: knownName,
      );
    }

    if (currentIntro != null && !tourismSignal) {
      return TurnAnalysis(
        'introduction',
        reply: _reply('introduction', language, currentIntro),
        knownName: currentIntro,
      );
    }

    if (!tourismSignal) {
      if (_howAreYouRe.hasMatch(ph)) {
        return TurnAnalysis(
          'how_are_you',
          reply: _reply('how_are_you', language, knownName),
          knownName: knownName,
        );
      }
      if (_greetingRe.hasMatch(ph)) {
        return TurnAnalysis(
          'greeting',
          reply: _reply('greeting', language, knownName),
          knownName: knownName,
        );
      }
      if (_thanksRe.hasMatch(ph)) {
        return TurnAnalysis(
          'thanks',
          reply: _reply('thanks', language, knownName),
          knownName: knownName,
        );
      }
      if (_goodbyeRe.hasMatch(ph)) {
        return TurnAnalysis(
          'goodbye',
          reply: _reply('goodbye', language, knownName),
          knownName: knownName,
        );
      }
    }

    final previous = previousTourismQuestion(turns);
    if (tourismSignal ||
        (previous != null && _needsHistoryContext(raw, turns))) {
      final usesContext = previous != null && _needsHistoryContext(raw, turns);
      return TurnAnalysis(
        'tourism',
        knownName: knownName,
        retrievalQuery: buildRetrievalQuery(raw, turns),
        followUp: usesContext,
        fallbackCity: detectCity(raw) ??
            (usesContext ? detectCity(previous) : null),
      );
    }

    return TurnAnalysis(
      'out_of_scope',
      reply: _reply('out_of_scope', language, knownName),
      knownName: knownName,
    );
  }
}

/// Résultat de l'analyse d'un tour de conversation.
class TurnAnalysis {
  final String intent;
  final String? reply;
  final String? knownName;
  final String? retrievalQuery;
  final bool followUp;
  final String? fallbackCity;

  const TurnAnalysis(
    this.intent, {
    this.reply,
    this.knownName,
    this.retrievalQuery,
    this.followUp = false,
    this.fallbackCity,
  });
}
