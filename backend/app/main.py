"""API FastAPI du guide touristique intelligent du Maroc.

Endpoints :
- GET  /health                    état du service et du mode RAG
- GET  /places                    lieux (filtres ville / catégorie / recherche)
- GET  /places/{id}/similar       recommandation item-based (F05)
- POST /chat                      chatbot RAG personnalisé, sources citées (F04)
- POST /cold-start                suggestions de démarrage à froid (F06)
"""

import json
import os
from pathlib import Path

from fastapi import FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware

from . import providers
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
    description="Chatbot RAG, recommandation item-based et démarrage à froid "
                "pour le guide touristique intelligent du Maroc.",
    version="0.1.0",
)

# Flutter Web runs on a different local origin/port than the API. Allow its
# browser requests (including the JSON preflight) to reach this development API.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)


# --------------------------------------------------------------------- utils
def _place_out(place: dict, lang: str) -> dict:
    sfx = "fr" if lang != "en" else "en"
    return {
        "id": place["id"],
        "name": place.get(f"name_{sfx}", place["name_fr"]),
        "city": place["city"],
        "category": place["category"],
        "description": place.get(f"description_{sfx}", ""),
        "hours": place.get(f"hours_{sfx}", ""),
        "price": place.get(f"price_{sfx}", ""),
        "price_level": place.get("price_level", 1),
        "address": place.get(f"address_{sfx}", ""),
        "rating": place.get("rating", 0),
        "reviews_count": place.get("reviews_count", 0),
        "tags": place.get("tags", []),
        "latitude": place.get("latitude"),
        "longitude": place.get("longitude"),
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
        place = ENGINE.places[chunk.place_id]
        lines.append("")
        name = place.get("name_en" if lang == "en" else "name_fr", place["name_fr"])
        desc = place.get("description_en" if lang == "en" else "description_fr", "")
        hours = place.get("hours_en" if lang == "en" else "hours_fr", "")
        price = place.get("price_en" if lang == "en" else "price_fr", "")
        if lang == "en":
            lines.append(f"[{rank}] **{name}** ({place['city']}) — {desc}")
            lines.append(f"    Practical info: {hours}; {price}.")
        else:
            lines.append(f"[{rank}] **{name}** ({place['city']}) — {desc}")
            lines.append(f"    Infos pratiques : {hours} ; {price}.")

    # Personnalisation douce à partir du profil (F04) : uniquement sur les
    # lieux déjà retrouvés, aucune information nouvelle inventée.
    if profile is not None:
        top_place = ENGINE.places[found[0][0].place_id]
        notes: list[str] = []
        if profile.interests and top_place["category"] in profile.interests:
            if lang == "en":
                notes.append(f"\"{top_place.get('name_en', top_place['name_fr'])}\" matches your interest in {top_place['category']}.")
            else:
                notes.append(f"« {top_place['name_fr']} » correspond à votre centre d'intérêt « {top_place['category']} ».")
        if profile.budget == "economique" and top_place.get("price_level", 1) == 0:
            notes.append("Entrée gratuite : adapté à un budget économique."
                         if lang != "en" else "Free entry: suitable for a tight budget.")
        if notes:
            lines.append("")
            lines.append(" ".join(notes))
    return "\n".join(lines)


# ------------------------------------------------------------------- routes
@app.get("/health")
def health():
    return {
        "status": "ok",
        "places": len(PLACES),
        "chunks": len(ENGINE.chunks),
        "llm": "configured" if providers.llm_configured() else "extractive-fallback",
        "embeddings": "api" if providers.embedding_configured() else "local-hash-384",
        "places_path": str(PLACES_PATH),
    }


@app.get("/places")
def list_places(city: str | None = None, category: str | None = None,
                q: str | None = None, lang: str = "fr"):
    out = []
    for place in PLACES:
        if city and normalize(place["city"]) != normalize(city):
            continue
        if category and place["category"] != category:
            continue
        if q and normalize(q) not in normalize(
            f"{place['name_fr']} {place.get('name_en', '')} {' '.join(place.get('tags', []))}"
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
    lang = "en" if request.language == "en" else "fr"
    found = ENGINE.search(request.question, city=request.city, lang=lang, top_k=4)
    generated = None
    if found:
        passages = [chunk.content for chunk, _ in found]
        generated = providers.llm_answer(request.question, passages, request.profile, lang)
    answer = generated or _extractive_answer(request.question, found, request.profile, lang)
    sources = []
    for rank, (chunk, score) in enumerate(found, start=1):
        place = ENGINE.places[chunk.place_id]
        sources.append(Source(
            rank=rank,
            place_id=place["id"],
            name_fr=place["name_fr"],
            name_en=place.get("name_en", place["name_fr"]),
            city=place["city"],
            category=place["category"],
            score=round(score, 4),
        ))
    return ChatResponse(answer=answer, sources=sources, language=lang)


@app.post("/cold-start")
def cold_start(request: ColdStartRequest):
    lang = "en" if request.language == "en" else "fr"
    places = ENGINE.cold_start(request.profile, city=request.city, limit=request.limit)
    return [_place_out(place, lang) for place in places]
