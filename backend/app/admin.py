"""Routes d'administration (F09) : lieux, passages RAG et modération des avis.

Toutes les routes exigent `Depends(require_admin)` : jeton Supabase vérifié
auprès de Supabase Auth et rôle `app_metadata.role == "admin"`.
Les écritures passent par la clé `service_role`, lue uniquement dans
l'environnement du backend (jamais renvoyée dans une réponse ou une erreur).
L'index RAG en mémoire (`ENGINE`) est tenu à jour pour que le repli local
reste cohérent avec Supabase.
"""

from __future__ import annotations

import re
import unicodedata
from datetime import datetime, timezone
from typing import Any
from urllib.parse import quote

from fastapi import APIRouter, Depends, HTTPException, Query

from . import supabase_admin
from .auth import require_admin
from .rag import EMBEDDING_DIM, place_metadata, place_text
from .schemas import (
    AdminChunkCreate,
    AdminChunkUpdate,
    AdminPlacePayload,
    AdminReviewUpdate,
)

router = APIRouter(prefix="/admin", tags=["admin"])

_ID_RE = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")


# --------------------------------------------------------------------- utils
def _engine():
    # Import tardif : `main` importe ce routeur avant de créer `ENGINE`.
    from .main import ENGINE

    return ENGINE


def _q(value: Any) -> str:
    """Valeur sûre pour un filtre PostgREST."""
    return quote(str(value), safe="")


def _in_filter(values: list[str]) -> str:
    return "in.(" + ",".join(_q(v) for v in values) + ")"


def _slugify(name: str) -> str:
    text = unicodedata.normalize("NFKD", (name or "").lower())
    text = "".join(c for c in text if not unicodedata.combining(c))
    text = re.sub(r"[^a-z0-9]+", "-", text).strip("-")
    return (text[:70].strip("-") or "lieu")


def _call(
    method: str,
    path: str,
    *,
    params: dict | None = None,
    json: Any = None,
    prefer: str | None = None,
) -> Any:
    if not supabase_admin.is_configured():
        raise HTTPException(
            status_code=503,
            detail=(
                "Supabase n'est pas configuré côté serveur : renseignez "
                "SUPABASE_URL et SUPABASE_SERVICE_ROLE_KEY dans backend/.env."
            ),
        )
    try:
        return supabase_admin.request(
            method, path, params=params, json=json, prefer=prefer
        )
    except supabase_admin.SupabaseAdminError as exc:
        raise HTTPException(status_code=exc.status_code, detail=exc.detail)


def _embed(text: str) -> list[float]:
    vector = _engine().embedder.embed(text)
    if len(vector) != EMBEDDING_DIM:
        raise HTTPException(
            status_code=422,
            detail=(
                f"Dimension des embeddings ({len(vector)}) incompatible avec la "
                f"colonne document_chunks.embedding vector({EMBEDDING_DIM}). "
                "Alignez EMBEDDING_MODEL avec le schéma avant de modifier les passages."
            ),
        )
    return [float(x) for x in vector]


def _fetch_place(place_id: str) -> dict | None:
    rows = _call(
        "GET",
        "/rest/v1/places",
        params={"select": "*", "id": f"eq.{_q(place_id)}"},
    )
    if isinstance(rows, list) and rows:
        return dict(rows[0])
    return None


def _require_place(place_id: str) -> dict:
    place = _fetch_place(place_id)
    if place is None:
        raise HTTPException(status_code=404, detail="Lieu introuvable dans Supabase.")
    return place


def _write_chunk_rows(rows: list[dict]) -> None:
    if not rows:
        return
    _call(
        "POST",
        "/rest/v1/document_chunks",
        params={"on_conflict": "place_id,lang"},
        json=rows,
        prefer="resolution=merge-duplicates,return=representation",
    )


def _mirror_place_chunks(place: dict, rows: list[dict]) -> None:
    engine = _engine()
    engine.places[place["id"]] = place
    for row in rows:
        engine.upsert_chunk(
            row["place_id"],
            row["lang"],
            row["content"],
            place=place,
            embedding=row["embedding"],
        )


def _place_chunk_rows(
    place: dict,
    previous: dict | None,
    existing_chunks: list[dict] | None,
) -> list[dict]:
    """Deux passages FR/EN dérivés du lieu.

    Lors d'une mise à jour, un passage personnalisé par l'administrateur
    (contenu différent du texte généré précédent) est conservé ; seules ses
    métadonnées ville/catégorie/lieu sont actualisées. Les passages générés
    automatiquement sont régénérés pour rester cohérents avec la fiche lieu.
    """
    by_lang = {
        str(row.get("lang")): row
        for row in (existing_chunks or [])
        if row.get("place_id") == place["id"]
    }
    rows: list[dict] = []
    for lang in ("fr", "en"):
        generated = place_text(place, lang).strip()
        previous_generated = place_text(previous, lang).strip() if previous else ""
        current = by_lang.get(lang)
        content = generated
        if current:
            stored = str(current.get("content") or "").strip()
            is_custom = bool(stored) and stored not in (previous_generated, generated)
            if is_custom:
                content = stored
        rows.append({
            "place_id": place["id"],
            "city": place["city"],
            "category": place["category"],
            "lang": lang,
            "content": content,
            "metadata": place_metadata(place),
            "embedding": _embed(content),
        })
    return rows


def _fetch_chunks_for_place(place_id: str) -> list[dict]:
    rows = _call(
        "GET",
        "/rest/v1/document_chunks",
        params={
            "select": "id,place_id,lang,content",
            "place_id": f"eq.{_q(place_id)}",
        },
    )
    return [dict(r) for r in rows] if isinstance(rows, list) else []


def _chunk_out(row: dict, place: dict | None) -> dict:
    place = place or {}
    name_fr = place.get("name_fr") or row.get("place_id") or ""
    return {
        "id": row.get("id"),
        "place_id": row.get("place_id"),
        "place_name_fr": name_fr,
        "place_name_en": place.get("name_en") or name_fr,
        "city": row.get("city") or place.get("city") or "",
        "category": row.get("category") or place.get("category") or "",
        "lang": row.get("lang"),
        "content": row.get("content") or "",
        "created_at": row.get("created_at"),
    }


# --------------------------------------------------------------------- routes
@router.get("/me")
def admin_me(admin: dict = Depends(require_admin)):
    return admin


@router.get("/places")
def admin_list_places(admin: dict = Depends(require_admin)):
    rows = _call(
        "GET",
        "/rest/v1/places",
        params={"select": "*", "order": "city.asc,name_fr.asc"},
    )
    return rows or []


@router.post("/places", status_code=201)
def admin_create_place(
    body: AdminPlacePayload,
    admin: dict = Depends(require_admin),
):
    payload = body.model_dump()
    requested_id = (payload.pop("id", None) or "").strip()
    if requested_id:
        if not _ID_RE.fullmatch(requested_id) or len(requested_id) > 80:
            raise HTTPException(
                status_code=422,
                detail="Identifiant invalide : minuscules, chiffres et tirets uniquement (2 à 80 caractères).",
            )
        place_id = requested_id
    else:
        place_id = _slugify(payload["name_fr"])
    if _fetch_place(place_id) is not None:
        raise HTTPException(
            status_code=409,
            detail=f"Un lieu avec l'identifiant « {place_id} » existe déjà.",
        )

    row = {"id": place_id, **payload}
    if row.get("name_en") is not None and not str(row["name_en"]).strip():
        row["name_en"] = None
    rows = _call(
        "POST",
        "/rest/v1/places",
        json=row,
        prefer="return=representation",
    )
    created = dict(rows[0]) if isinstance(rows, list) and rows else row

    chunk_rows = _place_chunk_rows(created, None, None)
    _write_chunk_rows(chunk_rows)
    _mirror_place_chunks(created, chunk_rows)
    return created


@router.put("/places/{place_id}")
def admin_update_place(
    place_id: str,
    body: AdminPlacePayload,
    admin: dict = Depends(require_admin),
):
    if body.id is not None and body.id.strip() and body.id.strip() != place_id:
        raise HTTPException(status_code=422, detail="Identifiant incohérent avec l'URL.")
    previous = _require_place(place_id)
    payload = body.model_dump()
    payload.pop("id", None)
    if payload.get("name_en") is not None and not str(payload["name_en"]).strip():
        payload["name_en"] = None

    rows = _call(
        "PATCH",
        "/rest/v1/places",
        params={"id": f"eq.{_q(place_id)}"},
        json=payload,
        prefer="return=representation",
    )
    updated = dict(rows[0]) if isinstance(rows, list) and rows else {**previous, **payload, "id": place_id}

    existing_chunks = _fetch_chunks_for_place(place_id)
    chunk_rows = _place_chunk_rows(updated, previous, existing_chunks)
    _write_chunk_rows(chunk_rows)
    _mirror_place_chunks(updated, chunk_rows)
    return updated


@router.delete("/places/{place_id}")
def admin_delete_place(place_id: str, admin: dict = Depends(require_admin)):
    _require_place(place_id)
    _call("DELETE", "/rest/v1/places", params={"id": f"eq.{_q(place_id)}"})
    _engine().remove_place(place_id)
    return {"deleted": True, "id": place_id}


@router.get("/chunks")
def admin_list_chunks(
    place_id: str | None = None,
    lang: str | None = Query(default=None, pattern="^(fr|en)$"),
    admin: dict = Depends(require_admin),
):
    params: dict[str, str] = {
        "select": "id,place_id,city,category,lang,content,created_at",
        "order": "place_id.asc,lang.asc",
    }
    if place_id:
        params["place_id"] = f"eq.{_q(place_id)}"
    if lang:
        params["lang"] = f"eq.{_q(lang)}"
    rows = _call("GET", "/rest/v1/document_chunks", params=params) or []
    places = _call(
        "GET", "/rest/v1/places", params={"select": "id,name_fr,name_en,city,category"}
    ) or []
    places_by_id = {str(p.get("id")): p for p in places if isinstance(p, dict)}
    return [
        _chunk_out(dict(row), places_by_id.get(str(row.get("place_id"))))
        for row in rows
        if isinstance(row, dict)
    ]


@router.post("/chunks", status_code=201)
def admin_create_chunk(
    body: AdminChunkCreate,
    admin: dict = Depends(require_admin),
):
    place = _require_place(body.place_id)
    existing = _call(
        "GET",
        "/rest/v1/document_chunks",
        params={
            "select": "id",
            "place_id": f"eq.{_q(body.place_id)}",
            "lang": f"eq.{_q(body.lang)}",
        },
    ) or []
    if existing:
        raise HTTPException(
            status_code=409,
            detail="Un passage existe déjà pour ce lieu et cette langue : modifiez-le.",
        )
    content = body.content.strip()
    row = {
        "place_id": body.place_id,
        "city": place.get("city") or "",
        "category": place.get("category") or "",
        "lang": body.lang,
        "content": content,
        "metadata": place_metadata(place),
        "embedding": _embed(content),
    }
    rows = _call(
        "POST",
        "/rest/v1/document_chunks",
        json=row,
        prefer="return=representation",
    )
    created = dict(rows[0]) if isinstance(rows, list) and rows else row
    engine = _engine()
    engine.places.setdefault(body.place_id, place)
    engine.upsert_chunk(
        body.place_id, body.lang, content, place=place, embedding=row["embedding"]
    )
    return _chunk_out(created, place)


@router.put("/chunks/{chunk_id}")
def admin_update_chunk(
    chunk_id: str,
    body: AdminChunkUpdate,
    admin: dict = Depends(require_admin),
):
    rows = _call(
        "GET",
        "/rest/v1/document_chunks",
        params={
            "select": "id,place_id,lang,content",
            "id": f"eq.{_q(chunk_id)}",
        },
    ) or []
    if not rows:
        raise HTTPException(status_code=404, detail="Passage introuvable.")
    chunk = dict(rows[0])
    place = _require_place(str(chunk["place_id"]))
    content = body.content.strip()
    vector = _embed(content)
    updated_rows = _call(
        "PATCH",
        "/rest/v1/document_chunks",
        params={"id": f"eq.{_q(chunk_id)}"},
        json={
            "content": content,
            "embedding": vector,
            "metadata": place_metadata(place),
            "city": place.get("city") or "",
            "category": place.get("category") or "",
        },
        prefer="return=representation",
    ) or []
    updated = dict(updated_rows[0]) if updated_rows else {**chunk, "content": content}
    engine = _engine()
    engine.places.setdefault(str(chunk["place_id"]), place)
    engine.upsert_chunk(
        str(chunk["place_id"]),
        str(chunk.get("lang") or "fr"),
        content,
        place=place,
        embedding=vector,
    )
    return _chunk_out(updated, place)


@router.delete("/chunks/{chunk_id}")
def admin_delete_chunk(chunk_id: str, admin: dict = Depends(require_admin)):
    rows = _call(
        "GET",
        "/rest/v1/document_chunks",
        params={"select": "id,place_id,lang", "id": f"eq.{_q(chunk_id)}"},
    ) or []
    if not rows:
        raise HTTPException(status_code=404, detail="Passage introuvable.")
    chunk = dict(rows[0])
    _call("DELETE", "/rest/v1/document_chunks", params={"id": f"eq.{_q(chunk_id)}"})
    _engine().remove_chunk(str(chunk["place_id"]), str(chunk.get("lang") or ""))
    return {"deleted": True, "id": chunk_id}


def _enrich_reviews(rows: list[dict]) -> list[dict]:
    place_ids = sorted({str(r.get("place_id")) for r in rows if r.get("place_id")})
    user_ids = sorted({str(r.get("user_id")) for r in rows if r.get("user_id")})
    places_by_id: dict[str, dict] = {}
    if place_ids:
        places = _call(
            "GET",
            "/rest/v1/places",
            params={"select": "id,name_fr,name_en,city", "id": _in_filter(place_ids)},
        ) or []
        places_by_id = {str(p.get("id")): p for p in places if isinstance(p, dict)}
    profiles_by_id: dict[str, dict] = {}
    if user_ids:
        profiles = _call(
            "GET",
            "/rest/v1/profiles",
            params={"select": "id,email", "id": _in_filter(user_ids)},
        ) or []
        profiles_by_id = {str(p.get("id")): p for p in profiles if isinstance(p, dict)}

    out: list[dict] = []
    for row in rows:
        place = places_by_id.get(str(row.get("place_id")), {})
        profile = profiles_by_id.get(str(row.get("user_id")), {})
        name_fr = place.get("name_fr") or row.get("place_id") or ""
        out.append({
            "id": row.get("id"),
            "place_id": row.get("place_id"),
            "place_name_fr": name_fr,
            "place_name_en": place.get("name_en") or name_fr,
            "author_email": profile.get("email") or row.get("author_email"),
            "rating": row.get("rating"),
            "comment": row.get("comment") or "",
            "created_at": row.get("created_at"),
            "moderation_status": row.get("moderation_status") or "visible",
            "moderated_by": row.get("moderated_by"),
            "moderated_at": row.get("moderated_at"),
        })
    return out


@router.get("/reviews")
def admin_list_reviews(admin: dict = Depends(require_admin)):
    rows = _call(
        "GET",
        "/rest/v1/reviews",
        params={
            "select": (
                "id,place_id,user_id,rating,comment,created_at,"
                "moderation_status,moderated_by,moderated_at"
            ),
            "order": "created_at.desc",
        },
    ) or []
    return _enrich_reviews([dict(r) for r in rows if isinstance(r, dict)])


@router.patch("/reviews/{review_id}")
def admin_moderate_review(
    review_id: str,
    body: AdminReviewUpdate,
    admin: dict = Depends(require_admin),
):
    existing = _call(
        "GET",
        "/rest/v1/reviews",
        params={"select": "id", "id": f"eq.{_q(review_id)}"},
    ) or []
    if not existing:
        raise HTTPException(status_code=404, detail="Avis introuvable.")
    now = datetime.now(timezone.utc).isoformat()
    rows = _call(
        "PATCH",
        "/rest/v1/reviews",
        params={"id": f"eq.{_q(review_id)}"},
        json={
            "moderation_status": body.status,
            "moderated_by": admin["id"] if _is_uuid(admin.get("id")) else None,
            "moderated_at": now,
        },
        prefer="return=representation",
    ) or []
    if not rows:
        raise HTTPException(status_code=404, detail="Avis introuvable.")
    updated = dict(rows[0])
    updated["moderation_status"] = body.status
    # L'avis vient d'être modéré : on complète lieu et auteur pour la réponse.
    place = _fetch_place(str(updated.get("place_id") or "")) or {}
    profile_rows = []
    if updated.get("user_id"):
        profile_rows = _call(
            "GET",
            "/rest/v1/profiles",
            params={"select": "id,email", "id": f"eq.{_q(updated['user_id'])}"},
        ) or []
    profile = dict(profile_rows[0]) if profile_rows else {}
    name_fr = place.get("name_fr") or updated.get("place_id") or ""
    return {
        "id": updated.get("id"),
        "place_id": updated.get("place_id"),
        "place_name_fr": name_fr,
        "place_name_en": place.get("name_en") or name_fr,
        "author_email": profile.get("email"),
        "rating": updated.get("rating"),
        "comment": updated.get("comment") or "",
        "created_at": updated.get("created_at"),
        "moderation_status": body.status,
        "moderated_by": updated.get("moderated_by"),
        "moderated_at": updated.get("moderated_at"),
    }


def _is_uuid(value: Any) -> bool:
    return bool(re.fullmatch(
        r"[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}",
        str(value or ""),
    ))


@router.delete("/reviews/{review_id}")
def admin_delete_review(review_id: str, admin: dict = Depends(require_admin)):
    existing = _call(
        "GET",
        "/rest/v1/reviews",
        params={"select": "id", "id": f"eq.{_q(review_id)}"},
    ) or []
    if not existing:
        raise HTTPException(status_code=404, detail="Avis introuvable.")
    _call("DELETE", "/rest/v1/reviews", params={"id": f"eq.{_q(review_id)}"})
    return {"deleted": True, "id": review_id}
