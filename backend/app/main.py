"""API FastAPI du guide touristique intelligent du Maroc.

Endpoints publics :
- GET  /health                    état du service et du mode RAG
- GET  /places                    lieux (filtres ville / catégorie / recherche)
- GET  /places/{id}/similar       recommandation item-based (F05)
- POST /chat                      assistant conversationnel RAG personnalisé (F04)
- POST /cold-start                suggestions de démarrage à froid (F06)

Endpoints d'administration (F09, JWT Supabase + rôle `app_metadata.role=admin`) :
- /admin/...                      lieux, passages RAG, modération des avis
"""

import json
import os
from pathlib import Path

from fastapi import FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware

from . import providers, supabase_admin
from .admin import router as admin_router
from .conversation import analyse_turn, mentioned_cities, trim_history
from .rag import RagEngine, normalize
from .schemas import (
    ChatRequest,
    ChatResponse,
    ColdStartRequest,
    SimilarResponse,
    Source,
)

ROOT = Path(__file__).resolve().parents[2]
PLACES_PATH = Path(os.environ.get("PLACES_PATH", ROOT / "data" / "places.json"))


def load_places() -> list[dict]:
    with PLACES_PATH.open(encoding="utf-8") as fh:
        return json.load(fh)


PLACES = load_places()
ENGINE = RagEngine(PLACES, embedder=providers.get_embedder())

app = FastAPI(
    title="Morocco Smart Travel — Backend RAG",
    description="Chatbot RAG conversationnel, recommandation item-based, "
                "démarrage à froid et administration pour le guide "
                "touristique intelligent du Maroc.",
    version="0.2.0",
)

# Flutter Web runs on a different local origin/port than the API. Allow its
# browser requests (including the JSON preflight) to reach this development API.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(admin_router)


# --------------------------------------------------------------------- utils
def _chunk_place(chunk) -> dict:
    """Lieu complet d'un passage : catalogue local + instantané des métadonnées.

    Les passages venant de Supabase peuvent concerner un lieu créé ou modifié
    via l'administration (absent du fichier local chargé au démarrage) : la
    réponse extractive et les sources s'appuient alors sur `chunk.metadata`.
    """
    base = dict(ENGINE.places.get(chunk.place_id) or {})
    meta = {k: v for k, v in (chunk.metadata or {}).items() if v is not None}
    base.update(meta)
    base.setdefault("id", chunk.place_id)
    if not base.get("name_fr"):
        base["name_fr"] = base.get("name_en") or chunk.place_id
    if not base.get("name_en"):
        base["name_en"] = base["name_fr"]
    base.setdefault("city", chunk.city)
    base.setdefault("category", chunk.category)
    for key in (
        "description_fr", "description_en", "hours_fr", "hours_en",
        "price_fr", "price_en", "address_fr", "address_en",
        "image_url", "image_credit",
    ):
        if base.get(key) is None:
            base[key] = ""
    if base.get("price_level") is None:
        base["price_level"] = 1
    if not base.get("tags"):
        base["tags"] = []
    return base


def _localized(place: dict, sfx: str, fallback_sfx: str = "fr") -> str:
    value = place.get(f"{sfx}") or place.get(f"{fallback_sfx}") or ""
    return str(value)


def _place_out(place: dict, lang: str) -> dict:
    sfx = "fr" if lang != "en" else "en"
    return {
        "id": place["id"],
        "name": place.get(f"name_{sfx}") or place["name_fr"],
        "city": place["city"],
        "category": place["category"],
        "description": place.get(f"description_{sfx}") or "",
        "hours": place.get(f"hours_{sfx}") or "",
        "price": place.get(f"price_{sfx}") or "",
        "price_level": place.get("price_level", 1),
        "address": place.get(f"address_{sfx}") or "",
        "rating": place.get("rating") or 0,
        "reviews_count": place.get("reviews_count") or 0,
        "tags": place.get("tags") or [],
        "latitude": place.get("latitude"),
        "longitude": place.get("longitude"),
        "image_url": place.get("image_url") or "",
        "image_credit": place.get("image_credit") or "",
    }


def _extractive_answer(question: str, found, profile, lang: str) -> str:
    """Réponse construite uniquement à partir des passages retrouvés."""
    if not found:
        if lang == "en":
            return ("I could not find reliable information about this in the "
                    "document base. Try asking about a specific place or city "
                    "(Marrakech, Fès, Agadir...) or rephrase your question.")
        return ("Je n'ai pas trouvé d'information fiable sur ce point dans la "
                "base documentaire. Essayez de demander un lieu ou une ville "
                "précise (Marrakech, Fès, Agadir...) ou reformulez votre question.")

    lines: list[str] = []
    if lang == "en":
        lines.append("Based on the document base, here is what best matches your question:")
    else:
        lines.append("D'après la base documentaire, voici ce qui correspond le mieux à votre question :")

    for rank, (chunk, _score) in enumerate(found, start=1):
        place = _chunk_place(chunk)
        lines.append("")
        if lang == "en":
            name = place.get("name_en") or place["name_fr"]
            desc = _localized(place, "description_en")
            hours = _localized(place, "hours_en")
            price = _localized(place, "price_en", "price_fr")
            lines.append(f"[{rank}] **{name}** ({place['city']}) — {desc}")
            lines.append(f"    Practical info: {hours}; {price}.")
        else:
            name = place["name_fr"]
            desc = _localized(place, "description_fr")
            hours = _localized(place, "hours_fr")
            price = _localized(place, "price_fr")
            lines.append(f"[{rank}] **{name}** ({place['city']}) — {desc}")
            lines.append(f"    Infos pratiques : {hours} ; {price}.")

    # Personnalisation douce à partir du profil (F04) : uniquement sur les
    # lieux déjà retrouvés, aucune information nouvelle inventée.
    if profile is not None:
        top_place = _chunk_place(found[0][0])
        notes: list[str] = []
        interests = list(getattr(profile, "interests", []) or [])
        if interests and top_place.get("category") in interests:
            if lang == "en":
                name = top_place.get("name_en") or top_place["name_fr"]
                notes.append(f"\"{name}\" matches your interest in {top_place['category']}.")
            else:
                notes.append(f"« {top_place['name_fr']} » correspond à votre centre d'intérêt « {top_place['category']} ».")
        budget = getattr(profile, "budget", None)
        if budget == "economique" and top_place.get("price_level", 1) == 0:
            notes.append("Entrée gratuite : adapté à un budget économique."
                         if lang != "en" else "Free entry: suitable for a tight budget.")
        if notes:
            lines.append("")
            lines.append(" ".join(notes))
    return "\n".join(lines)


def _sources_for(found) -> list[Source]:
    sources: list[Source] = []
    for rank, (chunk, score) in enumerate(found, start=1):
        place = _chunk_place(chunk)
        sources.append(Source(
            rank=rank,
            place_id=place["id"],
            name_fr=place["name_fr"],
            name_en=place.get("name_en") or place["name_fr"],
            city=place.get("city") or chunk.city,
            category=place.get("category") or chunk.category,
            score=round(float(score), 4),
            image_url=place.get("image_url") or "",
        ))
    return sources


def _resolve_cities(
    question: str, selected_city: str | None, analysis
) -> list[str]:
    """Villes autorisées pour une question touristique.

    Les villes nommées dans la question priment toujours sur la puce
    sélectionnée dans l'interface. À défaut, le suivi réutilise la ville de la
    question précédente, puis la puce de l'interface.
    """
    mentioned = mentioned_cities(question)
    if mentioned:
        return mentioned
    fallback = analysis.fallback_city or selected_city
    return [fallback] if fallback else []


# ------------------------------------------------------------------- routes
@app.get("/health")
def health():
    return {
        "status": "ok",
        "places": len(ENGINE.places),
        "chunks": len(ENGINE.chunks),
        "llm": "configured" if providers.llm_configured() else "extractive-fallback",
        "embeddings": "api" if providers.embedding_configured() else "local-hash-384",
        "vector_store": (
            "supabase"
            if supabase_admin.is_configured()
            else "local-fallback"
        ),
        "admin": "configured" if supabase_admin.is_configured() else "not-configured",
        "places_path": str(PLACES_PATH),
    }


@app.get("/places")
def list_places(city: str | None = None, category: str | None = None,
                q: str | None = None, lang: str = "fr"):
    out = []
    for place in ENGINE.places.values():
        if city and normalize(place["city"]) != normalize(city):
            continue
        if category and place["category"] != category:
            continue
        if q and normalize(q) not in normalize(
            f"{place['name_fr']} {place.get('name_en') or ''} {' '.join(place.get('tags') or [])}"
        ):
            continue
        out.append(_place_out(place, lang))
    return out


@app.get("/places/{place_id}/similar", response_model=SimilarResponse)
def similar(place_id: str, top_k: int = Query(default=5, ge=1, le=20), lang: str = "fr"):
    if place_id not in ENGINE.places:
        raise HTTPException(status_code=404, detail="Lieu introuvable")
    found = ENGINE.similar(place_id, top_k=top_k)
    return {
        "place_id": place_id,
        "similar": [
            {**_place_out(place, lang), "score": round(score, 4)}
            for place, score in found
        ],
    }


@app.post("/chat", response_model=ChatResponse)
def chat(request: ChatRequest):
    """Assistant conversationnel : intentions d'abord, RAG seulement si utile.

    - salutations, présentations, remerciements, rappel du prénom, questions
      sur l'assistant ou hors périmètre : réponse directe, sans RAG ni sources ;
    - question touristique (ou suivi court d'une question touristique) :
      recherche des passages, réponse LLM ancrée si configurée, sinon réponse
      extractive sourcée ; absence de source = réponse honnête sans lieu.
    """
    lang = "en" if request.language == "en" else "fr"
    history = trim_history([turn.model_dump() for turn in request.history])
    analysis = analyse_turn(request.question, history, lang)

    if analysis.intent != "tourism":
        return ChatResponse(
            answer=analysis.reply or "",
            sources=[],
            language=lang,
            intent=analysis.intent,
        )

    query = analysis.retrieval_query or request.question.strip()
    cities = _resolve_cities(request.question, request.city, analysis)
    city = cities[0] if len(cities) == 1 else None

    if len(cities) > 1:
        # Une recherche par ville garantit que chaque ville demandée est
        # représentée, sans laisser une puce ou la proximité vectorielle
        # écraser une des villes de la comparaison.
        per_city: list[list] = []
        for name in cities:
            rows = providers.supabase_vector_search(
                query, ENGINE.embedder, city=name, lang=lang, top_k=4
            )
            if rows is None:
                rows = ENGINE.search(query, city=name, lang=lang, top_k=4)
            per_city.append(rows[:2])
        found = []
        for rank in range(2):
            for rows in per_city:
                if rank < len(rows):
                    found.append(rows[rank])
        found = found[:4]
    else:
        found = providers.supabase_vector_search(
            query, ENGINE.embedder, city=city, lang=lang, top_k=4
        )
        if found is None:
            found = ENGINE.search(query, city=city, lang=lang, top_k=4)
        # Dernière garde : ne jamais présenter un lieu d'une ville non demandée
        # (qu'elle vienne de la question, du suivi ou de l'interface).
        if city:
            wanted = normalize(city)
            found = [
                item for item in found
                if normalize(_chunk_place(item[0]).get("city") or item[0].city) == wanted
            ]

    generated = None
    if found:
        passages = [chunk.content for chunk, _ in found]
        generated = providers.llm_answer(
            query,
            passages,
            request.profile,
            lang,
            history=history,
            known_name=analysis.known_name,
            city=city,
        )

    answer = generated or _extractive_answer(request.question, found, request.profile, lang)
    return ChatResponse(
        answer=answer,
        sources=_sources_for(found),
        language=lang,
        intent="tourism",
    )


@app.post("/cold-start")
def cold_start(request: ColdStartRequest):
    lang = "en" if request.language == "en" else "fr"
    places = ENGINE.cold_start(request.profile, city=request.city, limit=request.limit)
    return [_place_out(place, lang) for place in places]
