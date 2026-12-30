"""Moteur RAG du projet (F04) et recommandation item-based (F05).

Pipeline conforme au cahier des charges :
- le document-source est découpé **par lieu** (un chunk FR + un chunk EN par lieu),
  avec métadonnées ville / catégorie ;
- chaque chunk est transformé en embedding ;
- à chaque question, les passages les plus proches sont retrouvés
  (**filtrés par ville** si une ville est précisée), puis transmis au LLM
  avec le profil de l'utilisateur si un provider est configuré ;
- sinon, réponse **extractive** construite uniquement à partir des passages
  retrouvés, avec sources citées.

Embeddings : par défaut TF-IDF haché déterministe (384 dimensions, bibliothèque
standard uniquement, gratuit et local). Si une clé d'API d'embeddings est
fournie, `providers.get_embedder` bascule sur le provider distant ; la
dimension du provider doit alors être alignée avec `supabase/schema.sql`
(colonne `document_chunks.embedding`).
"""

import hashlib
import math
import re
import unicodedata
from collections import Counter
from dataclasses import dataclass, field

EMBEDDING_DIM = 384
MIN_SCORE = 0.08

STOPWORDS = {
    "le", "la", "les", "de", "des", "du", "un", "une", "et", "est", "à", "a",
    "au", "aux", "en", "dans", "sur", "pour", "par", "que", "qui", "quoi",
    "ce", "cette", "ces", "je", "nous", "vous", "tu", "il", "elle", "on",
    "mon", "ma", "mes", "ton", "ta", "tes", "son", "sa", "ses", "notre",
    "votre", "avec", "sans", "plus", "très", "quel", "quelle", "quels",
    "quelles", "où", "quand", "comment", "est-ce", "the", "a", "an", "and",
    "is", "of", "to", "in", "for", "what", "where", "when", "how", "can",
    "i", "we", "you", "my", "me", "at", "on", "with", "about",
}

# Mots-clés associés à chaque centre d'intérêt (personnalisation + cold-start).
INTEREST_KEYWORDS = {
    "culture": ["culture", "patrimoine", "histoire", "historique", "monument",
                "architecture", "musée", "musee", "palais", "kasbah", "médina",
                "medina", "temple", "mosquée", "mosquee", "cathédrale"],
    "nature": ["nature", "jardin", "parc", "randonnée", "randonnee",
               "panorama", "vue", "paysage", "montagne", "désert", "desert"],
    "gastronomie": ["gastronomie", "cuisine", "restaurant", "café", "cafe",
                    "thé", "the à la menthe", "spécialité", "specialite",
                    "marché", "marche", "nourriture"],
    "artisanat": ["artisanat", "souk", "souks", "marché", "marche", "shopping",
                  "boutique", "cuir", "tapis", "épices", "epices"],
    "plage": ["plage", "mer", "baignade", "surf", "océan", "ocean", "côte", "cote"],
    "aventure": ["aventure", "excursion", "safari", "randonnée", "randonnee",
                 "activité", "activite", "croisière", "croisiere", "téléphérique",
                 "telepherique"],
}


def normalize(text: str) -> str:
    text = unicodedata.normalize("NFKD", text.lower())
    text = "".join(c for c in text if not unicodedata.combining(c))
    return text


def tokenize(text: str) -> list[str]:
    tokens = re.findall(r"[a-z0-9]+", normalize(text))
    return [t for t in tokens if len(t) > 2 and t not in STOPWORDS]


def cosine(a: list[float], b: list[float]) -> float:
    dot = sum(x * y for x, y in zip(a, b))
    na = math.sqrt(sum(x * x for x in a))
    nb = math.sqrt(sum(y * y for y in b))
    if na == 0 or nb == 0:
        return 0.0
    return dot / (na * nb)


class HashEmbedder:
    """Embeddings TF-IDF hachés : déterministe, gratuit, hors-ligne."""

    def __init__(self, dim: int = EMBEDDING_DIM):
        self.dim = dim
        self.idf: dict[str, float] = {}

    def fit(self, texts: list[str]) -> "HashEmbedder":
        df: Counter = Counter()
        for text in texts:
            for tok in set(tokenize(text)):
                df[tok] += 1
        n = max(len(texts), 1)
        self.idf = {tok: math.log((n + 1) / (c + 1)) + 1.0 for tok, c in df.items()}
        return self

    def embed(self, text: str) -> list[float]:
        vec = [0.0] * self.dim
        for tok, count in Counter(tokenize(text)).items():
            weight = (1.0 + math.log(count)) * self.idf.get(tok, 1.0)
            # Hachage stable (MD5) : les embeddings restent identiques entre
            # redémarrages, condition pour les stocker dans pgvector.
            bucket = int(hashlib.md5(tok.encode("utf-8")).hexdigest()[:8], 16) % self.dim
            vec[bucket] += weight
        norm = math.sqrt(sum(v * v for v in vec))
        if norm > 0:
            vec = [v / norm for v in vec]
        return vec


@dataclass
class Chunk:
    place_id: str
    city: str
    category: str
    lang: str  # "fr" | "en"
    content: str
    embedding: list[float] = field(default_factory=list)
    tokens: set = field(default_factory=set)
    # Instantané du lieu au moment de l'indexation : permet de construire une
    # réponse extractive et des sources cohérentes même quand le lieu vient de
    # Supabase (créé/modifié via l'administration) et n'est pas dans le
    # catalogue local chargé au démarrage.
    metadata: dict = field(default_factory=dict)


PLACE_SNAPSHOT_FIELDS = (
    "name_fr", "name_en", "city", "category",
    "description_fr", "description_en", "hours_fr", "hours_en",
    "price_fr", "price_en", "price_level", "address_fr", "address_en",
    "latitude", "longitude", "tags", "image_url", "image_credit",
)


def place_metadata(place: dict) -> dict:
    """Champs du lieu utiles aux sources et réponses extractives."""
    return {key: place.get(key) for key in PLACE_SNAPSHOT_FIELDS if key in place}


def place_text(place: dict, lang: str) -> str:
    sfx = "fr" if lang == "fr" else "en"
    def _value(key: str) -> str:
        value = place.get(key)
        return "" if value is None else str(value)

    return (
        f"{_value(f'name_{sfx}') or _value('name_fr')}. "
        f"{_value('city')}. "
        f"{_value('category')}. "
        f"{_value(f'description_{sfx}')} "
        f"{_value(f'hours_{sfx}')}. "
        f"{_value(f'price_{sfx}')}. "
        f"{_value(f'address_{sfx}')}. "
        f"{' '.join(place.get('tags') or [])}"
    )


class RagEngine:
    """Indexe les lieux (un chunk par lieu et par langue) et sert la recherche."""

    def __init__(self, places: list[dict], embedder=None):
        self.places = {p["id"]: p for p in places}
        self.embedder = embedder or HashEmbedder()
        self.chunks: list[Chunk] = []
        texts_fr = [place_text(p, "fr") for p in places]
        texts_en = [place_text(p, "en") for p in places]
        if isinstance(self.embedder, HashEmbedder):
            self.embedder.fit(texts_fr + texts_en)
        for place in places:
            for lang, text in (("fr", place_text(place, "fr")),
                               ("en", place_text(place, "en"))):
                self.chunks.append(self._build_chunk(place, lang, text))

    def _build_chunk(self, place: dict, lang: str, content: str,
                     embedding: list[float] | None = None) -> Chunk:
        return Chunk(
            place_id=place["id"],
            city=str(place.get("city") or ""),
            category=str(place.get("category") or ""),
            lang=lang,
            content=content,
            embedding=embedding if embedding is not None else self.embedder.embed(content),
            tokens=set(tokenize(content)),
            metadata=place_metadata(place),
        )

    # -- Mise à jour incrémentale (administration F09) -------------------
    def upsert_place(self, place: dict) -> None:
        """Remplace un lieu et ses deux passages (FR/EN) dans l'index local."""
        place_id = place["id"]
        self.places[place_id] = place
        self.chunks = [c for c in self.chunks if c.place_id != place_id]
        for lang in ("fr", "en"):
            content = place_text(place, lang)
            self.chunks.append(self._build_chunk(place, lang, content))

    def remove_place(self, place_id: str) -> None:
        self.places.pop(place_id, None)
        self.chunks = [c for c in self.chunks if c.place_id != place_id]

    def upsert_chunk(self, place_id: str, lang: str, content: str,
                     place: dict | None = None,
                     embedding: list[float] | None = None) -> Chunk:
        """Remplace (ou ajoute) le passage d'un lieu pour une langue donnée."""
        self.chunks = [
            c for c in self.chunks
            if not (c.place_id == place_id and c.lang == lang)
        ]
        info = place or self.places.get(place_id) or {
            "id": place_id, "city": "", "category": "",
        }
        vec = embedding if embedding is not None else self.embedder.embed(content)
        chunk = Chunk(
            place_id=place_id,
            city=str(info.get("city") or ""),
            category=str(info.get("category") or ""),
            lang=lang,
            content=content,
            embedding=vec,
            tokens=set(tokenize(content)),
            metadata=place_metadata(info),
        )
        self.chunks.append(chunk)
        return chunk

    def remove_chunk(self, place_id: str, lang: str) -> None:
        self.chunks = [
            c for c in self.chunks
            if not (c.place_id == place_id and c.lang == lang)
        ]

    # -- Recherche de passages (F04) ------------------------------------
    def search(self, question: str, city: str | None = None,
               lang: str = "fr", top_k: int = 4) -> list[tuple[Chunk, float]]:
        q_vec = self.embedder.embed(question)
        q_tokens = set(tokenize(question))
        # Avec le provider lexical local, exiger au moins un token commun
        # connu du corpus : évite les faux positifs par collision de hachage
        # sur des questions hors domaine (le chatbot doit alors s'abstenir).
        require_overlap = isinstance(self.embedder, HashEmbedder)
        results: list[tuple[Chunk, float]] = []
        for chunk in self.chunks:
            if chunk.lang != lang:
                continue
            if city and normalize(chunk.city) != normalize(city):
                continue
            if require_overlap and q_tokens and not (q_tokens & chunk.tokens):
                continue
            score = cosine(q_vec, chunk.embedding)
            if score >= MIN_SCORE:
                results.append((chunk, score))
        results.sort(key=lambda item: item[1], reverse=True)
        return results[:top_k]

    # -- Recommandation item-based (F05) --------------------------------
    def similar(self, place_id: str, top_k: int = 5) -> list[tuple[dict, float]]:
        source = self.places.get(place_id)
        if source is None:
            return []
        src_vec = self.embedder.embed(place_text(source, "fr"))
        scored: list[tuple[dict, float]] = []
        for place in self.places.values():
            if place["id"] == place_id:
                continue
            vec = self.embedder.embed(place_text(place, "fr"))
            scored.append((place, cosine(src_vec, vec)))
        scored.sort(key=lambda item: item[1], reverse=True)
        return scored[:top_k]

    # -- Suggestions de démarrage à froid (F06) -------------------------
    def cold_start(self, profile, city: str | None = None,
                   limit: int = 6) -> list[dict]:
        interests = set(getattr(profile, "interests", []) or [])
        budget = getattr(profile, "budget", None)
        scored: list[tuple[float, dict]] = []
        for place in self.places.values():
            if city and normalize(place["city"]) != normalize(city):
                continue
            score = 0.0
            if place["category"] in interests:
                score += 3.0
            tag_text = " ".join(place.get("tags", [])).lower()
            for interest in interests:
                for kw in INTEREST_KEYWORDS.get(interest, []):
                    if kw in tag_text or kw in normalize(place_text(place, "fr")):
                        score += 0.5
            # Budget : prioriser les lieux gratuits/abordables si budget serré.
            if budget == "economique" and place.get("price_level", 1) <= 1:
                score += 1.0
            elif budget == "economique" and place.get("price_level", 1) >= 3:
                score -= 1.0
            score += float(place.get("rating", 0)) / 10.0  # départage
            scored.append((score, place))
        scored.sort(key=lambda item: item[0], reverse=True)
        return [place for _, place in scored[:limit]]
