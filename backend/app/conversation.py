"""Détection d'intention et logique conversationnelle de l'assistant.

Ce module ne dépend ni de FastAPI ni de la base : il est testable seul et
reproduit exactement les mêmes règles que le moteur local mobile
(`mobile/lib/services/chat_intent_engine.dart`). Toute évolution des règles
doit être reportée dans les deux fichiers et couverte par les tests des deux
côtés, afin que le repli hors-ligne se comporte comme le backend.

Intentions reconnues :
- salutations, « comment ça va », remerciements, au revoir ;
- présentation de l'utilisateur (« je m'appelle Rayane ») et rappel du prénom
  depuis l'historique (« comment je m'appelle ? ») ;
- présentation de l'assistant (« qui es-tu ? ») ;
- question touristique (déclenche le RAG), y compris une question de suivi
  courte qui s'appuie sur le dernier échange touristique ;
- hors périmètre : aucune recherche RAG, réponse honnête sans source.
"""

from __future__ import annotations

import re
import unicodedata
from dataclasses import dataclass
from typing import Any, Sequence

MAX_HISTORY_MESSAGES = 10
MAX_HISTORY_CHARS = 800
TOTAL_HISTORY_CHARS = 4000

# --------------------------------------------------------------------- texte
_APOSTROPHES = str.maketrans({"’": "'", "‘": "'", "ʼ": "'"})


def normalize(text: str) -> str:
    """Minuscules, apostrophes ASCII, sans accents (pour la détection)."""
    text = (text or "").translate(_APOSTROPHES).lower()
    text = text.replace("œ", "oe").replace("æ", "ae")
    text = unicodedata.normalize("NFKD", text)
    return "".join(c for c in text if not unicodedata.combining(c))


def phrase(text: str) -> str:
    """Forme normalisée sans ponctuation, utilisée pour comparer aux listes."""
    clean = normalize(text)
    clean = re.sub(r"[!?.,;:…\"«»()\[\]{}]+", " ", clean)
    clean = re.sub(r"[-–—]+", " ", clean)
    return " ".join(clean.split())


# --------------------------------------------------------------------- prénoms
_NAME_TOKEN = r"[^\W\d_]+(?:['-][^\W\d_]+)*"

_EXPLICIT_INTRO_RE = re.compile(
    r"(?:^|[\s,;:.\-])(?:je\s+m'appelle|moi\s+c'est|mon\s+(?:nom|pr[eé]nom)\s+est|"
    r"je\s+me\s+nomme|on\s+m'appelle|my\s+name\s+is|my\s+name's|"
    r"you\s+can\s+call\s+me|call\s+me)\s+(" + _NAME_TOKEN + r")(?=$|[\s,;:.!?])",
    re.IGNORECASE,
)
_SUIS_RE = re.compile(
    r"^(?:je\s+suis|i\s+am|i'm)\s+(" + _NAME_TOKEN + r")$",
    re.IGNORECASE,
)

# Mots qui suivent souvent « je suis / I am » sans être un prénom.
_SUIS_BLOCKLIST = {
    # français
    "a", "au", "aux", "en", "dans", "sur", "de", "du", "des", "le", "la",
    "les", "un", "une", "l", "d", "ici", "perdu", "perdue", "desole",
    "desolee", "interesse", "interessee", "pret", "prete", "marocain",
    "marocaine", "francais", "francaise", "touriste", "etudiant", "etudiante",
    "content", "contente", "heureux", "heureuse", "fatigue", "fatiguee",
    "stresse", "stressee", "curieux", "curieuse", "passionne", "passionnee",
    "debutant", "debutante", "solo", "seul", "seule", "accompagne",
    "accompagnee", "bloque", "bloquee", "paume", "paumee", "maroc", "fes",
    "rabat", "agadir", "tanger", "casablanca", "marrakech",
    # anglais
    "an", "the", "in", "at", "on", "from", "to", "here", "there", "lost",
    "sorry", "fine", "good", "ok", "okay", "well", "great", "tired", "happy",
    "excited", "ready", "curious", "interested", "looking", "going",
    "travelling", "traveling", "visiting", "staying", "tourist", "moroccan",
    "english", "french", "student", "alone", "new", "beginner", "busy",
    "hungry", "thirsty", "done", "back", "morocco", "fez",
}
_EXPLICIT_BLOCKLIST = {"pas", "not", "un", "une", "a", "an", "the", "le", "la", "les"}


def _capitalize_name(raw: str) -> str:
    value = raw.strip(" '\"")
    for sep in ("-", "'"):
        value = sep.join(
            part[:1].upper() + part[1:].lower() if part else part
            for part in value.split(sep)
        )
    return value


def _plausible_name(raw: str, *, explicit: bool) -> bool:
    if not raw or len(raw) > 40 or len(raw) < 2:
        return False
    key = normalize(raw)
    if not key:
        return False
    if explicit:
        return key not in _EXPLICIT_BLOCKLIST
    return key not in _SUIS_BLOCKLIST


def find_introduced_name(text: str) -> str | None:
    """Extrait un prénom d'une présentation explicite en FR ou EN.

    « je m'appelle Rayane », « mon nom est Rayane », « my name is Rayane »
    sont reconnus où qu'ils soient dans la phrase. « je suis / I am X » n'est
    retenu que si toute la phrase est cette présentation et que X n'est pas
    un mot courant (pour ne pas confondre « je suis à Marrakech » avec un
    prénom).
    """
    cleaned = (text or "").translate(_APOSTROPHES).strip()
    if not cleaned:
        return None
    explicit = _EXPLICIT_INTRO_RE.search(cleaned)
    if explicit:
        candidate = explicit.group(1)
        return _capitalize_name(candidate) if _plausible_name(candidate, explicit=True) else None
    core = re.sub(r"^[\s!?.,;:…]+|[\s!?.,;:…]+$", "", " ".join(cleaned.split()))
    match = _SUIS_RE.fullmatch(core)
    if match:
        candidate = match.group(1)
        return _capitalize_name(candidate) if _plausible_name(candidate, explicit=False) else None
    return None


def recall_name(history: Sequence[dict], current: str | None = None) -> str | None:
    """Prénom le plus récent explicitement donné par l'utilisateur.

    Le prénom n'est jamais déduit du profil ni inventé : seule la parole de
    l'utilisateur (message courant ou historique `user`) est consultée.
    """
    candidates: list[str] = []
    if current:
        candidates.append(current)
    for turn in reversed(list(history or [])):
        if turn.get("role") == "user":
            candidates.append(str(turn.get("content") or ""))
    for text in candidates:
        name = find_introduced_name(text)
        if name:
            return name
    return None


# ------------------------------------------------------------------ historique
def trim_history(
    history: Sequence[Any] | None,
    *,
    max_messages: int = MAX_HISTORY_MESSAGES,
    max_chars: int = MAX_HISTORY_CHARS,
    total_chars: int = TOTAL_HISTORY_CHARS,
) -> list[dict[str, str]]:
    """Historique récent borné, ordonné du plus ancien au plus récent.

    - seuls les rôles `user` et `assistant` sont conservés ;
    - chaque message est tronqué à `max_chars` caractères ;
    - on garde au plus `max_messages` messages et `total_chars` au total ;
    - un message assistant orphelin en tête est retiré.
    """
    items: list[dict[str, str]] = []
    for turn in history or []:
        if isinstance(turn, dict):
            role = str(turn.get("role") or "")
            content = str(turn.get("content") or "")
        else:
            role = str(getattr(turn, "role", "") or "")
            content = str(getattr(turn, "content", "") or "")
        if role not in ("user", "assistant"):
            continue
        content = " ".join(content.split())
        if not content:
            continue
        if len(content) > max_chars:
            content = content[: max_chars - 1].rstrip() + "…"
        items.append({"role": role, "content": content})

    items = items[-max_messages:]
    while items and items[0]["role"] != "user":
        items.pop(0)
    while len(items) > 1 and sum(len(i["content"]) for i in items) > total_chars:
        items.pop(0)
        while items and items[0]["role"] != "user":
            items.pop(0)
    return items


# ------------------------------------------------------------------ tourisme
_CITY_ALIASES: dict[str, tuple[str, ...]] = {
    "Casablanca": ("casablanca",),
    "Marrakech": ("marrakech", "marrakesh"),
    "Tanger": ("tanger", "tangier"),
    "Fès": ("fes", "fez"),
    "Rabat": ("rabat",),
    "Agadir": ("agadir",),
}
_CITY_RE = re.compile(
    r"\b(" + "|".join(alias for aliases in _CITY_ALIASES.values() for alias in aliases) + r")\b"
)

TOURISM_KEYWORDS: tuple[str, ...] = (
    # Maroc et villes couvertes
    "maroc", "morocco", "marocain", "marocaine", "moroccan",
    "casablanca", "marrakech", "marrakesh", "tanger", "tangier", "fes",
    "fez", "rabat", "agadir",
    # autres destinations marocaines fréquentes
    "chefchaouen", "essaouira", "meknes", "volubilis", "merzouga", "sahara",
    "atlas", "ouarzazate", "taghazout", "ifrane", "dakhla", "todra", "dades",
    "ait ben haddou", "jemaa", "koutoubia", "majorelle", "bahia", "agdal",
    "palmeraie", "spartel", "hercule", "habous",
    # lieux et patrimoine
    "lieu", "lieux", "endroit", "endroits", "site", "sites", "monument",
    "monuments", "musee", "musees", "museum", "museums", "medina", "medinas",
    "kasbah", "kasbahs", "palais", "palace", "jardin", "jardins", "garden",
    "gardens", "plage", "plages", "beach", "beaches", "souk", "souks",
    "marche", "marches", "market", "markets", "mosquee", "mosque",
    "cathedrale", "cathedral", "tombeau", "tombeaux", "ruine", "ruines",
    "rempart", "remparts", "corniche", "port", "vallee", "montagne",
    "montagnes", "desert", "oasis", "cascade", "cascades", "grotte",
    "grottes", "phare", "parc", "parcs", "quartier", "quartiers",
    # thématiques / catégories
    "culture", "culturel", "culturelle", "culturels", "patrimoine",
    "histoire", "historique", "historiques", "nature", "gastronomie",
    "gastronomique", "cuisine", "restaurant", "restaurants", "cafe", "cafes",
    "artisanat", "artisan", "artisans", "shopping", "achat", "achats", "mer",
    "surf", "aventure", "randonnee", "randonnees", "hiking", "trek",
    "detente", "famille", "enfants", "kids", "couple", "amis", "friends",
    "romantique",
    # actions / séjour
    "visiter", "visite", "visites", "visit", "visits", "visiting", "voir",
    "decouvrir", "discover", "explorer", "exploration", "tourisme",
    "touriste", "touristes", "tourist", "tourists", "touristique",
    "touristiques", "voyage", "voyages", "trip", "trips", "travel", "sejour",
    "sejours", "stay", "itineraire", "itineraires", "itinerary", "excursion",
    "excursions", "activite", "activites", "activity", "activities",
    "que faire", "quoi faire", "ou aller", "ou manger", "ou dormir",
    "ou sortir", "ou visiter", "ou voir", "ou se baigner", "quoi visiter",
    "quoi voir", "que visiter", "que voir", "what to do", "what to see",
    "what to visit", "where to go", "where to eat", "where to stay",
    "things to do", "must see", "must-see",
    # informations pratiques
    "horaire", "horaires", "hours", "opening", "ouvert", "ouverte",
    "ouverts", "ouvertes", "open", "ferme", "fermee", "closed", "prix",
    "tarif", "tarifs", "price", "prices", "cout", "coute", "coutent", "cost",
    "combien", "gratuit", "gratuite", "free", "entree", "entrees",
    "admission", "ticket", "tickets", "billet", "billets", "reservation",
    "reservations", "booking", "adresse", "address", "acces", "accessible",
    "transport", "bus", "taxi", "train", "aeroport", "airport", "gare",
    "station", "parking", "meteo", "climat", "saison", "saisons", "duree",
    "guide", "guidee", "conseil", "conseils", "recommande", "recommandes",
    "recommandation", "recommandations", "suggestion", "suggestions", "idee",
    "idees", "programme", "planning", "budget", "hebergement", "hotel",
    "hotels", "riad", "riads", "auberge", "auberges", "dormir", "sleep",
    "manger", "eat", "diner", "dejeuner", "petit dejeuner", "boire", "hammam",
    "spa", "spectacle", "festival", "evenement", "souvenir", "souvenirs",
    "photo", "photos", "photographie", "panorama", "vue", "vues",
    "coucher du soleil", "sunset", "sunrise", "lever du soleil", "balade",
    "promenade", "promenades", "velo", "quad", "cheval", "chameau", "bateau",
    "plongee", "peche", "kitesurf", "golf", "meilleur", "meilleurs",
    "meilleure", "meilleures", "incontournable", "incontournables", "typique",
    "traditionnel", "traditionnelle", "pas cher", "abordable", "luxe",
    "bon plan", "bons plans", "quelle heure", "a quelle heure", "comment aller",
    "how to get", "is it open", "how much", "do i need", "worth it",
    "best place", "best places", "hidden gem", "hidden gems",
)
_TOURISM_RE = re.compile(
    r"(?<![a-z0-9])(?:" + "|".join(re.escape(k) for k in sorted(TOURISM_KEYWORDS, key=len, reverse=True)) + r")(?![a-z0-9])"
)

_CONTEXT_HINT_RE = re.compile(
    r"(?<![a-z0-9])(?:horaires?|hours|opening|prix|tarifs?|prices?|cout|coutent?|coute|cost|"
    r"plus de details|plus de precisions|details?|precise|precisions?|developpe|davantage|"
    r"tell me more|more details?|more info|elaborate|explain|pourquoi|why|quand|when|"
    r"quelle heure|combien|how much|how many|lequel|laquelle|lesquels|which one|"
    r"what about|how about)(?![a-z0-9])"
)
_FOLLOWUP_START_RE = re.compile(r"^(?:et|and|what about|how about|et pour|et si|alors|so)\b")


def mentioned_cities(text: str) -> list[str]:
    """Villes couvertes citées dans le texte, dans leur ordre d'apparition.

    Les alias d'une même ville (« Marrakech » / « Marrakesh », « Fès » / « Fez »)
    sont rabattus sur le nom canonique et dédupliqués.
    """
    cities: list[str] = []
    for match in _CITY_RE.finditer(phrase(text)):
        alias = match.group(1)
        for city, aliases in _CITY_ALIASES.items():
            if alias in aliases:
                if city not in cities:
                    cities.append(city)
                break
    return cities


def detect_city(text: str) -> str | None:
    """Ville couverte explicitement citée dans le texte (une seule)."""
    cities = mentioned_cities(text)
    return cities[0] if len(cities) == 1 else None


def is_tourism_text(text: str) -> bool:
    return bool(_TOURISM_RE.search(phrase(text)))


def _is_follow_up_phrase(ph: str) -> bool:
    return bool(_FOLLOWUP_START_RE.search(ph) or _CONTEXT_HINT_RE.search(ph))


# ------------------------------------------------------------------ intentions
_NAME_RECALL_RE = re.compile(
    r"(?<![a-z])(?:comment (?:je|tu) m'appelles?|comment je me nomme|"
    r"quel est mon (?:nom|prenom)|c'est quoi mon (?:nom|prenom)|"
    r"tu te (?:souviens|rappelles) de mon (?:nom|prenom)|"
    r"tu (?:connais|sais) mon (?:nom|prenom)|tu te souviens de moi|qui suis je|"
    r"what(?:'s| is) my name|who am i|do you (?:remember|know) my name|"
    r"remember my name)(?![a-z])"
)

_ASSISTANT_INFO = {
    "qui es tu", "tu es qui", "qui etes vous", "vous etes qui", "que peux tu faire",
    "que sais tu faire", "que fais tu", "a quoi sers tu", "tu sers a quoi",
    "tu peux m'aider", "peux tu m'aider", "what can you do", "who are you",
    "what are you", "how can you help", "what do you do", "can you help me",
    "help", "aide", "aide moi",
}

_HOW_ARE_YOU_RE = re.compile(
    r"^(?:(?:bonjour|bonsoir|salut|coucou|hello|hi|hey) )?"
    r"(?:comment ca va|comment vas tu|comment tu vas|comment allez vous|"
    r"comment va tu|ca va|ca va bien|tu vas bien|vous allez bien|la forme|"
    r"et toi|et vous|how are you|how are you doing|how's it going|"
    r"how is it going|how do you do|how are things|and you|what about you|"
    r"how about you)$"
)

_GREETING_RE = re.compile(
    r"^(?:bonjour|bonsoir|salut|coucou|salam|salam alaykoum|assalam alaykoum|"
    r"assalamou alaykoum|hello|hi|hey|good morning|good afternoon|good evening|"
    r"morning|greetings)"
    r"(?: (?:a tous|a vous|a toutes|tout le monde|there|everyone|everybody))*$"
)

_THANKS_RE = re.compile(r"^(?:merci|mille mercis|thanks|thank you|thx)\b")
_GOODBYE_RE = re.compile(
    r"^(?:au revoir|a bientot|a plus|a la prochaine|bye|goodbye|good bye|"
    r"see you(?: soon)?|take care|bonne journee|bonne soiree|bonne nuit|"
    r"good night|have a nice day)\b"
)


@dataclass
class TurnAnalysis:
    intent: str
    reply: str | None
    known_name: str | None = None
    retrieval_query: str | None = None
    follow_up: bool = False
    fallback_city: str | None = None


def _reply(intent: str, lang: str, name: str | None = None) -> str:
    en = lang == "en"
    if intent == "greeting":
        if en:
            return f"Hello {name}! How can I help you today?" if name else "Hello! How can I help you today?"
        return (
            f"Bonjour {name} ! Que puis-je faire pour vous aujourd'hui ?"
            if name
            else "Bonjour ! Que puis-je faire pour vous aujourd'hui ?"
        )
    if intent == "how_are_you":
        if en:
            who = f", {name}" if name else ""
            return f"I'm doing well, thank you{who}! What would you like to discover in Morocco?"
        who = f", {name}" if name else ""
        return f"Je vais bien, merci{who} ! Qu'aimeriez-vous découvrir au Maroc ?"
    if intent == "introduction":
        if en:
            return (
                f"Nice to meet you, {name}! Welcome. Would you like to explore a city "
                "or plan a trip to Morocco?"
            )
        return (
            f"Enchanté, {name} ! Bienvenue. Souhaitez-vous découvrir une ville en "
            "particulier ou préparer un voyage au Maroc ?"
        )
    if intent == "name_recall":
        if name:
            return f"Your name is {name}." if en else f"Vous vous appelez {name}."
        if en:
            return (
                "I don't know your name yet — you haven't told me. For example, "
                "say \"My name is ...\"."
            )
        return (
            "Je ne connais pas encore votre prénom : vous ne me l'avez pas encore dit. "
            "Dites-moi par exemple « Je m'appelle … »."
        )
    if intent == "assistant_info":
        if en:
            return (
                "I am your travel assistant for Morocco. I can help you discover places "
                "and cities, their opening hours, prices and practical tips from our "
                "document base, with cited sources."
            )
        return (
            "Je suis votre assistant touristique pour le Maroc. Je peux vous aider à "
            "découvrir des lieux et des villes, leurs horaires, tarifs et conseils "
            "pratiques à partir de notre base documentaire, avec les sources citées."
        )
    if intent == "thanks":
        if en:
            who = f", {name}" if name else ""
            return f"You're welcome{who}! Would you like ideas for a city or an activity?"
        who = f", {name}" if name else ""
        return f"Avec plaisir{who} ! Vous cherchez des idées pour une ville ou une activité ?"
    if intent == "goodbye":
        if en:
            who = f", {name}" if name else ""
            return f"Goodbye{who}! I'll be here if you have any question about Morocco."
        who = f", {name}" if name else ""
        return f"À bientôt{who} ! Je serai là si vous avez une question sur le Maroc."
    # hors périmètre ou absence de source fiable
    if en:
        return (
            "I couldn't find reliable information about this in the document base. "
            "I'm a travel assistant specialising in Morocco: try asking about a "
            "specific place or city (Marrakech, Fès, Agadir…)."
        )
    return (
        "Je n'ai pas trouvé d'information fiable sur ce point dans la base "
        "documentaire. Je suis un assistant touristique spécialisé sur le Maroc : "
        "essayez de demander un lieu ou une ville précise (Marrakech, Fès, Agadir…)."
    )


def previous_tourism_question(history: Sequence[dict] | None) -> str | None:
    """Dernier message utilisateur de l'historique s'il portait sur le tourisme."""
    for turn in reversed(list(history or [])):
        if turn.get("role") == "user":
            content = str(turn.get("content") or "")
            return content if is_tourism_text(content) else None
    return None


def _needs_history_context(question: str, history: Sequence[dict] | None) -> bool:
    previous = previous_tourism_question(history)
    if not previous:
        return False
    ph = phrase(question)
    # Une question qui nomme une ville est autonome : elle ne doit pas
    # hériter du contexte (et donc d'une autre ville) du tour précédent.
    if mentioned_cities(question):
        return False
    if _is_follow_up_phrase(ph):
        return True
    tokens = ph.split()
    return len(tokens) <= 4


def build_retrieval_query(question: str, history: Sequence[dict] | None) -> str:
    """Requête RAG : la question courante, complétée par le contexte si suivi."""
    current = " ".join((question or "").split())
    previous = previous_tourism_question(history)
    if previous and _needs_history_context(question, history):
        combined = f"{current} {' '.join(previous.split())}"
        return combined[:600]
    return current


def analyse_turn(
    question: str,
    history: Sequence[dict] | None = None,
    lang: str = "fr",
) -> TurnAnalysis:
    """Classe le tour courant et produit une réponse directe hors RAG."""
    language = "en" if lang == "en" else "fr"
    turns = list(history or [])
    raw = (question or "").strip()
    ph = phrase(raw)
    current_intro = find_introduced_name(raw)
    prior_name = recall_name(turns)
    known_name = current_intro or prior_name
    tourism_signal = is_tourism_text(ph)

    if ph and _NAME_RECALL_RE.search(ph):
        return TurnAnalysis("name_recall", _reply("name_recall", language, prior_name), known_name)

    if ph in _ASSISTANT_INFO:
        return TurnAnalysis("assistant_info", _reply("assistant_info", language, known_name), known_name)

    if current_intro and not tourism_signal:
        return TurnAnalysis("introduction", _reply("introduction", language, current_intro), current_intro)

    if not tourism_signal:
        if _HOW_ARE_YOU_RE.fullmatch(ph):
            return TurnAnalysis("how_are_you", _reply("how_are_you", language, known_name), known_name)
        if _GREETING_RE.fullmatch(ph):
            return TurnAnalysis("greeting", _reply("greeting", language, known_name), known_name)
        if _THANKS_RE.search(ph):
            return TurnAnalysis("thanks", _reply("thanks", language, known_name), known_name)
        if _GOODBYE_RE.search(ph):
            return TurnAnalysis("goodbye", _reply("goodbye", language, known_name), known_name)

    previous = previous_tourism_question(turns)
    if tourism_signal or (previous is not None and _needs_history_context(raw, turns)):
        uses_context = previous is not None and _needs_history_context(raw, turns)
        return TurnAnalysis(
            "tourism",
            None,
            known_name,
            retrieval_query=build_retrieval_query(raw, turns),
            follow_up=uses_context,
            fallback_city=(
                detect_city(raw)
                or (detect_city(previous) if uses_context and previous else None)
            ),
        )

    return TurnAnalysis("out_of_scope", _reply("out_of_scope", language, known_name), known_name)
