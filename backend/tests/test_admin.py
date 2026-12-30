"""Administration (F09) : contrôle d'accès serveur, CRUD lieux/passages/avis."""

import uuid

import httpx
import pytest
from fastapi import HTTPException
from fastapi.testclient import TestClient

from app import auth, supabase_admin
from app.admin import router as admin_router  # noqa: F401 (import check)
from app.auth import require_admin
from app.main import ENGINE, app

client = TestClient(app)

ADMIN_ID = "11111111-1111-4111-8111-111111111111"
USER_ID = "22222222-2222-4222-8222-222222222222"
USER_ID_2 = "33333333-3333-4333-8333-333333333333"


@pytest.fixture
def admin_override():
    app.dependency_overrides[require_admin] = lambda: {
        "id": ADMIN_ID,
        "email": "admin@example.test",
        "role": "admin",
    }
    yield
    app.dependency_overrides.pop(require_admin, None)


def _configured(monkeypatch):
    monkeypatch.setenv("SUPABASE_URL", "https://project.supabase.co")
    monkeypatch.setenv("SUPABASE_SERVICE_ROLE_KEY", "service-role-test-only")


def _http_response(status_code: int, payload: dict):
    request = httpx.Request("GET", "https://project.supabase.co/auth/v1/user")
    return httpx.Response(status_code, json=payload, request=request)


# ------------------------------------------------------ authentification
def test_admin_requires_bearer_token(monkeypatch):
    _configured(monkeypatch)
    response = client.get("/admin/me")
    assert response.status_code == 401
    assert "Authentification" in response.json()["detail"]

    response = client.get("/admin/me", headers={"Authorization": "Basic abc"})
    assert response.status_code == 401


def test_admin_verification_uses_supabase_auth_and_rejects_expired_token(monkeypatch):
    _configured(monkeypatch)
    monkeypatch.setattr(
        auth.httpx,
        "get",
        lambda *a, **k: _http_response(401, {"message": "invalid JWT"}),
    )
    response = client.get(
        "/admin/me", headers={"Authorization": "Bearer expired-token"}
    )
    assert response.status_code == 401
    assert "expirée" in response.json()["detail"]


def test_admin_verification_unavailable_without_supabase_config(monkeypatch):
    monkeypatch.setenv("SUPABASE_URL", "")
    monkeypatch.setenv("SUPABASE_SERVICE_ROLE_KEY", "")
    response = client.get(
        "/admin/me", headers={"Authorization": "Bearer whatever"}
    )
    assert response.status_code == 503


def test_plain_user_is_rejected_even_with_admin_in_user_metadata(monkeypatch):
    _configured(monkeypatch)
    monkeypatch.setattr(auth.httpx, "get", lambda *a, **k: _http_response(200, {
        "id": USER_ID,
        "email": "user@example.test",
        "app_metadata": {"provider": "email", "role": "user"},
        # Champ modifiable par le client : ne doit JAMAIS accorder le rôle admin.
        "user_metadata": {"role": "admin"},
    }))
    headers = {"Authorization": "Bearer valid-user-token"}
    for path in ("/admin/me", "/admin/places", "/admin/chunks", "/admin/reviews"):
        response = client.get(path, headers=headers)
        assert response.status_code == 403, path
        assert "administrateur" in response.json()["detail"]
    response = client.delete(
        "/admin/reviews/00000000-0000-0000-0000-000000000000", headers=headers
    )
    assert response.status_code == 403


def test_account_without_role_and_user_metadata_only_is_rejected(monkeypatch):
    _configured(monkeypatch)
    monkeypatch.setattr(auth.httpx, "get", lambda *a, **k: _http_response(200, {
        "id": USER_ID,
        "email": "user@example.test",
        "app_metadata": {},
        "user_metadata": {"role": "admin"},
    }))
    response = client.get(
        "/admin/me", headers={"Authorization": "Bearer token"}
    )
    assert response.status_code == 403

    # app_metadata non dictionnaire : refus sans erreur serveur.
    monkeypatch.setattr(auth.httpx, "get", lambda *a, **k: _http_response(200, {
        "id": USER_ID, "app_metadata": "admin", "user_metadata": {"role": "admin"},
    }))
    assert client.get(
        "/admin/me", headers={"Authorization": "Bearer token"}
    ).status_code == 403


def test_admin_is_accepted_only_from_app_metadata_role(monkeypatch):
    _configured(monkeypatch)
    monkeypatch.setattr(auth.httpx, "get", lambda *a, **k: _http_response(200, {
        "id": ADMIN_ID,
        "email": "admin@example.test",
        "app_metadata": {"provider": "email", "role": "admin"},
        "user_metadata": {"role": "user"},
    }))
    response = client.get(
        "/admin/me", headers={"Authorization": "Bearer admin-token"}
    )
    assert response.status_code == 200
    assert response.json() == {
        "id": ADMIN_ID, "email": "admin@example.test", "role": "admin",
    }


def test_admin_routes_refuse_non_admin_before_touching_database(monkeypatch):
    _configured(monkeypatch)
    monkeypatch.setattr(auth.httpx, "get", lambda *a, **k: _http_response(200, {
        "id": USER_ID,
        "app_metadata": {"role": "user"},
        "user_metadata": {"role": "admin"},
    }))

    def _forbidden_request(*args, **kwargs):
        raise AssertionError("aucune requête base ne doit partir pour un non-admin")

    monkeypatch.setattr(supabase_admin, "request", _forbidden_request)
    response = client.post(
        "/admin/places",
        headers={"Authorization": "Bearer user-token"},
        json={"name_fr": "Test", "city": "Fès", "category": "culture"},
    )
    assert response.status_code == 403


# ------------------------------------------------ CRUD admin (store simulé)
class FakeSupabase:
    """PostgREST en mémoire : vérifie les appels émis par les routes admin."""

    def __init__(self):
        self.places: dict[str, dict] = {}
        self.chunks: list[dict] = []
        self.reviews: list[dict] = []
        self.profiles: dict[str, dict] = {}
        self._seq = 0

    # -- helpers ---------------------------------------------------------
    def _next(self, prefix: str) -> str:
        self._seq += 1
        return f"{prefix}-{self._seq}"

    @staticmethod
    def _select(row: dict, select: str | None) -> dict:
        if not select or select == "*":
            return dict(row)
        return {key: row.get(key) for key in select.split(",")}

    @staticmethod
    def _matches(row: dict, params: dict | None) -> bool:
        for key, raw in (params or {}).items():
            if key in ("select", "order", "on_conflict"):
                continue
            value = str(raw)
            if value.startswith("eq."):
                if str(row.get(key)) != value[3:]:
                    return False
            elif value.startswith("in.(") and value.endswith(")"):
                allowed = value[4:-1].split(",")
                if str(row.get(key)) not in allowed:
                    return False
        return True

    @staticmethod
    def _ordered(rows: list[dict], order: str | None) -> list[dict]:
        if not order:
            return rows
        result = list(rows)
        for spec in reversed(order.split(",")):
            key, _, direction = spec.partition(".")
            result.sort(
                key=lambda r: str(r.get(key) or ""),
                reverse=direction == "desc",
            )
        return result

    def _table(self, path: str) -> str:
        return path.rstrip("/").split("/")[-1]

    # -- API -------------------------------------------------------------
    def request(self, method, path, *, params=None, json=None, prefer=None, timeout=8.0):
        method = method.upper()
        table = self._table(path)
        params = params or {}
        select = params.get("select")

        if table == "places":
            if method == "GET":
                rows = [r for r in self.places.values() if self._matches(r, params)]
                return [self._select(r, select) for r in self._ordered(rows, params.get("order"))]
            if method == "POST":
                row = dict(json)
                if row["id"] in self.places:
                    raise supabase_admin.SupabaseAdminError(409, "Conflit : lieu déjà existant.")
                row.setdefault("reviews_count", 0)
                row.setdefault("created_at", "2026-01-01T00:00:00+00:00")
                self.places[row["id"]] = row
                return [self._select(row, select)]
            if method == "PATCH":
                out = []
                for row in self.places.values():
                    if self._matches(row, params):
                        row.update(json)
                        out.append(self._select(row, select))
                return out
            if method == "DELETE":
                for key in [k for k, r in self.places.items() if self._matches(r, params)]:
                    self.places.pop(key)
                    self.chunks = [c for c in self.chunks if c["place_id"] != key]
                    self.reviews = [r for r in self.reviews if r["place_id"] != key]
                return None

        if table == "document_chunks":
            if method == "GET":
                rows = [r for r in self.chunks if self._matches(r, params)]
                return [self._select(r, select) for r in self._ordered(rows, params.get("order"))]
            if method == "POST":
                rows = json if isinstance(json, list) else [json]
                out = []
                for incoming in rows:
                    existing = next(
                        (
                            c for c in self.chunks
                            if c["place_id"] == incoming["place_id"]
                            and c["lang"] == incoming["lang"]
                        ),
                        None,
                    )
                    if existing is not None and prefer and "merge-duplicates" in prefer:
                        existing.update(incoming)
                        out.append(self._select(existing, select))
                    else:
                        if existing is not None:
                            raise supabase_admin.SupabaseAdminError(409, "Conflit : passage déjà existant.")
                        row = {"id": self._next("chunk"), **incoming}
                        row.setdefault("created_at", "2026-01-01T00:00:00+00:00")
                        self.chunks.append(row)
                        out.append(self._select(row, select))
                return out
            if method == "PATCH":
                out = []
                for row in self.chunks:
                    if self._matches(row, params):
                        row.update(json)
                        out.append(self._select(row, select))
                return out
            if method == "DELETE":
                self.chunks = [c for c in self.chunks if not self._matches(c, params)]
                return None

        if table == "reviews":
            if method == "GET":
                rows = [r for r in self.reviews if self._matches(r, params)]
                return [self._select(r, select) for r in self._ordered(rows, params.get("order"))]
            if method == "PATCH":
                out = []
                for row in self.reviews:
                    if self._matches(row, params):
                        row.update(json)
                        out.append(self._select(row, select))
                return out
            if method == "DELETE":
                self.reviews = [r for r in self.reviews if not self._matches(r, params)]
                return None

        if table == "profiles" and method == "GET":
            rows = [r for r in self.profiles.values() if self._matches(r, params)]
            return [self._select(r, select) for r in rows]

        raise AssertionError(f"Appel inattendu au faux Supabase : {method} {path} {params}")


PLACE_PAYLOAD = {
    "name_fr": "Nouveau Lieu",
    "name_en": "New Place",
    "city": "Fès",
    "category": "culture",
    "description_fr": "Un lieu créé depuis l'administration.",
    "description_en": "A place created from the admin area.",
    "hours_fr": "Tous les jours de 9h à 17h",
    "hours_en": "Daily 9am to 5pm",
    "price_fr": "Gratuit",
    "price_en": "Free",
    "price_level": 0,
    "address_fr": "Médina, Fès",
    "address_en": "Medina, Fès",
    "rating": 4.5,
    "latitude": 34.06,
    "longitude": -4.98,
    "tags": ["culture", "patrimoine", "culture"],
    "image_url": "https://example.test/photo.jpg",
    "image_credit": "Auteur · CC-BY · Wikimedia Commons",
}


@pytest.fixture
def fake_store(monkeypatch, admin_override):
    _configured(monkeypatch)
    store = FakeSupabase()
    store.profiles[USER_ID] = {"id": USER_ID, "email": "voyageur@example.test"}
    store.profiles[USER_ID_2] = {"id": USER_ID_2, "email": "autre@example.test"}
    store.places["lieu-existant"] = {
        "id": "lieu-existant", "name_fr": "Lieu Existant", "name_en": "Existing Place",
        "city": "Marrakech", "category": "nature", "description_fr": "Ancien texte.",
        "description_en": "Old text.", "reviews_count": 3,
    }
    store.reviews = [
        {
            "id": "review-1", "user_id": USER_ID, "place_id": "lieu-existant",
            "rating": 5, "comment": "Superbe lieu", "created_at": "2026-01-02T10:00:00+00:00",
            "moderation_status": "visible", "moderated_by": None, "moderated_at": None,
        },
        {
            "id": "review-2", "user_id": USER_ID_2, "place_id": "lieu-existant",
            "rating": 1, "comment": "Commentaire à modérer", "created_at": "2026-01-03T10:00:00+00:00",
            "moderation_status": "visible", "moderated_by": None, "moderated_at": None,
        },
    ]
    monkeypatch.setattr(supabase_admin, "request", store.request)
    created_ids = []
    try:
        yield store, created_ids
    finally:
        # Ne pas laisser l'index en mémoire modifié par les tests.
        for place_id in ["nouveau-lieu", "lieu-existant", "kasbah-test", *created_ids]:
            ENGINE.remove_place(place_id)
            ENGINE.places.pop(place_id, None)
            # Restaure les lieux locaux standards éventuellement écrasés.
        from app.main import PLACES
        from app.rag import RagEngine
        original = {p["id"]: p for p in PLACES}
        for place_id in ["nouveau-lieu", "lieu-existant", "kasbah-test", *created_ids]:
            if place_id in original:
                ENGINE.upsert_place(original[place_id])


def test_admin_places_crud_syncs_chunks_and_engine(fake_store):
    store, created_ids = fake_store

    # --- Création ---------------------------------------------------------
    response = client.post("/admin/places", json=PLACE_PAYLOAD)
    assert response.status_code == 201, response.text
    created = response.json()
    assert created["id"] == "nouveau-lieu"
    assert created["tags"] == ["culture", "patrimoine"]
    assert "nouveau-lieu" in store.places
    created_ids.append("nouveau-lieu")

    assert len(store.chunks) == 2
    assert {c["lang"] for c in store.chunks} == {"fr", "en"}
    assert all(c["metadata"]["name_fr"] == "Nouveau Lieu" for c in store.chunks)
    assert all(len(c["embedding"]) == 384 for c in store.chunks)
    assert "Nouveau Lieu" in ENGINE.places["nouveau-lieu"]["name_fr"]
    local_chunks = [c for c in ENGINE.chunks if c.place_id == "nouveau-lieu"]
    assert len(local_chunks) == 2

    # --- Doublon ------------------------------------------------------------
    duplicate = client.post("/admin/places", json=PLACE_PAYLOAD)
    assert duplicate.status_code == 409
    assert "existe déjà" in duplicate.json()["detail"]

    # --- Liste --------------------------------------------------------------
    listed = client.get("/admin/places")
    assert listed.status_code == 200
    assert {"lieu-existant", "nouveau-lieu"} <= {p["id"] for p in listed.json()}

    # --- Mise à jour : passages générés régénérés ---------------------------
    update_payload = {
        **PLACE_PAYLOAD,
        "name_fr": "Nouveau Lieu Modifié",
        "description_fr": "Description mise à jour depuis l'admin.",
        "category": "nature",
    }
    updated = client.put("/admin/places/nouveau-lieu", json=update_payload)
    assert updated.status_code == 200, updated.text
    assert updated.json()["name_fr"] == "Nouveau Lieu Modifié"
    assert store.places["nouveau-lieu"]["reviews_count"] == 0

    chunks = client.get("/admin/chunks", params={"place_id": "nouveau-lieu"}).json()
    assert len(chunks) == 2
    assert all("embedding" not in c for c in chunks)
    by_lang = {c["lang"]: c for c in chunks}
    assert "Description mise à jour" in by_lang["fr"]["content"]
    assert by_lang["fr"]["place_name_fr"] == "Nouveau Lieu Modifié"
    assert by_lang["fr"]["category"] == "nature"
    local_fr = next(
        c for c in ENGINE.chunks if c.place_id == "nouveau-lieu" and c.lang == "fr"
    )
    assert "Description mise à jour" in local_fr.content
    assert "un lieu créé depuis l'administration" not in local_fr.content.lower()

    # --- Passage personnalisé conservé lors d'une nouvelle MAJ du lieu ------
    custom = "Passage personnalisé par l'administrateur pour ce lieu."
    edited = client.put(
        f"/admin/chunks/{by_lang['fr']['id']}", json={"content": custom}
    )
    assert edited.status_code == 200, edited.text
    assert edited.json()["content"] == custom
    assert any(
        c.place_id == "nouveau-lieu" and c.lang == "fr" and c.content == custom
        for c in ENGINE.chunks
    )

    second_update = client.put("/admin/places/nouveau-lieu", json={
        **update_payload, "description_fr": "Encore une autre description.",
    })
    assert second_update.status_code == 200
    chunks_after = {
        c["lang"]: c
        for c in client.get("/admin/chunks", params={"place_id": "nouveau-lieu"}).json()
    }
    assert chunks_after["fr"]["content"] == custom  # personnalisé conservé
    assert "Encore une autre description" not in chunks_after["fr"]["content"]
    # Le passage EN généré suit toujours la fiche lieu (nom + métadonnées).
    assert chunks_after["en"]["place_name_fr"] == "Nouveau Lieu Modifié"


def test_admin_chunks_crud_and_conflicts(fake_store):
    store, _ = fake_store
    store.places["kasbah-test"] = {
        "id": "kasbah-test", "name_fr": "Kasbah Test", "name_en": "Test Kasbah",
        "city": "Rabat", "category": "culture", "description_fr": "Une kasbah.",
    }

    created = client.post("/admin/chunks", json={
        "place_id": "kasbah-test", "lang": "fr",
        "content": "Un passage rédigé manuellement pour la kasbah de test.",
    })
    assert created.status_code == 201, created.text
    chunk = created.json()
    assert chunk["place_name_fr"] == "Kasbah Test"
    assert chunk["city"] == "Rabat"
    assert "embedding" not in chunk
    assert any(c.place_id == "kasbah-test" and c.lang == "fr" for c in ENGINE.chunks)

    conflict = client.post("/admin/chunks", json={
        "place_id": "kasbah-test", "lang": "fr",
        "content": "Deuxième passage pour le même lieu et la même langue.",
    })
    assert conflict.status_code == 409
    assert "existe déjà" in conflict.json()["detail"]

    missing_place = client.post("/admin/chunks", json={
        "place_id": "inconnu", "lang": "fr",
        "content": "Passage pour un lieu qui n'existe pas du tout.",
    })
    assert missing_place.status_code == 404

    listed = client.get(
        "/admin/chunks", params={"place_id": "kasbah-test", "lang": "fr"}
    ).json()
    assert len(listed) == 1 and listed[0]["id"] == chunk["id"]

    updated = client.put(
        f"/admin/chunks/{chunk['id']}",
        json={"content": "Contenu du passage corrigé après relecture."},
    )
    assert updated.status_code == 200
    assert updated.json()["content"] == "Contenu du passage corrigé après relecture."
    local = next(c for c in ENGINE.chunks if c.place_id == "kasbah-test")
    assert local.content == "Contenu du passage corrigé après relecture."

    deleted = client.delete(f"/admin/chunks/{chunk['id']}")
    assert deleted.status_code == 200
    assert not any(c.place_id == "kasbah-test" for c in store.chunks)
    assert not any(c.place_id == "kasbah-test" for c in ENGINE.chunks)
    assert client.delete(f"/admin/chunks/{chunk['id']}").status_code == 404
    assert client.put(
        f"/admin/chunks/{chunk['id']}", json={"content": "Contenu suffisamment long."}
    ).status_code == 404


def test_admin_reviews_moderation_and_deletion(fake_store):
    store, _ = fake_store

    listed = client.get("/admin/reviews")
    assert listed.status_code == 200
    data = listed.json()
    assert len(data) == 2
    assert {r["id"] for r in data} == {"review-1", "review-2"}
    first = next(r for r in data if r["id"] == "review-1")
    assert first["place_name_fr"] == "Lieu Existant"
    assert first["place_name_en"] == "Existing Place"
    assert first["author_email"] == "voyageur@example.test"
    assert first["moderation_status"] == "visible"

    hidden = client.patch("/admin/reviews/review-1", json={"status": "hidden"})
    assert hidden.status_code == 200, hidden.text
    body = hidden.json()
    assert body["moderation_status"] == "hidden"
    assert body["moderated_by"] == ADMIN_ID
    assert body["moderated_at"]
    assert store.reviews[0]["moderation_status"] == "hidden"
    assert store.reviews[0]["moderated_by"] == ADMIN_ID

    visible = client.patch("/admin/reviews/review-1", json={"status": "visible"})
    assert visible.status_code == 200
    assert visible.json()["moderation_status"] == "visible"

    invalid = client.patch("/admin/reviews/review-1", json={"status": "deleted"})
    assert invalid.status_code == 422
    missing = client.patch(
        "/admin/reviews/00000000-0000-0000-0000-000000000000",
        json={"status": "hidden"},
    )
    assert missing.status_code == 404

    deleted = client.delete("/admin/reviews/review-2")
    assert deleted.status_code == 200
    assert [r["id"] for r in client.get("/admin/reviews").json()] == ["review-1"]
    assert client.delete("/admin/reviews/review-2").status_code == 404


def test_admin_delete_place_cascades_and_updates_engine(fake_store):
    store, _ = fake_store
    response = client.post("/admin/places", json=PLACE_PAYLOAD)
    assert response.status_code == 201
    assert "nouveau-lieu" in ENGINE.places
    assert any(c.place_id == "nouveau-lieu" for c in ENGINE.chunks)

    deleted = client.delete("/admin/places/nouveau-lieu")
    assert deleted.status_code == 200
    assert "nouveau-lieu" not in store.places
    assert not any(c.place_id == "nouveau-lieu" for c in store.chunks)
    assert "nouveau-lieu" not in ENGINE.places
    assert not any(c.place_id == "nouveau-lieu" for c in ENGINE.chunks)
    assert client.delete("/admin/places/nouveau-lieu").status_code == 404


def test_admin_place_identifier_validation(fake_store):
    store, _ = fake_store
    bad = client.post("/admin/places", json={**PLACE_PAYLOAD, "id": "Identifiant Invalide!"})
    assert bad.status_code == 422
    mismatch = client.put(
        "/admin/places/lieu-existant",
        json={**PLACE_PAYLOAD, "id": "autre-id"},
    )
    assert mismatch.status_code == 422
    missing = client.put("/admin/places/absent", json=PLACE_PAYLOAD)
    assert missing.status_code == 404


def test_supabase_missing_migration_gives_actionable_detail():
    for status, payload, code in (
        (403, {"code": "42501", "message": "permission denied for table places"}, "42501"),
        (400, {"code": "42703", "message": "column reviews.moderation_status does not exist"}, "42703"),
        (404, {"code": "PGRST202", "message": "Could not find function public.is_admin"}, "PGRST202"),
    ):
        error = supabase_admin._http_error(_http_response(status, payload))
        assert error.detail, code
        assert "20261223_admin.sql" in error.detail, code
        assert "éditeur SQL" in error.detail, code


def test_admin_requires_supabase_configuration(monkeypatch, admin_override):
    monkeypatch.setenv("SUPABASE_URL", "")
    monkeypatch.setenv("SUPABASE_SERVICE_ROLE_KEY", "")
    response = client.get("/admin/places")
    assert response.status_code == 503
    assert "Supabase n'est pas configuré" in response.json()["detail"]
    response = client.delete("/admin/places/lieu-existant")
    assert response.status_code == 503
