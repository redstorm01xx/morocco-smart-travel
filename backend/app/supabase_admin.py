"""Accès REST Supabase côté serveur avec la clé `service_role`.

Cette clé n'est lue que dans l'environnement du backend (jamais dans Flutter,
jamais journalisée, jamais renvoyée dans une erreur). Toutes les erreurs sont
traduites en `SupabaseAdminError` avec un message lisible et sans secret.
"""

from __future__ import annotations

import os
from typing import Any

import httpx


class SupabaseAdminError(Exception):
    def __init__(self, status_code: int, detail: str, upstream_status: int | None = None):
        super().__init__(detail)
        self.status_code = status_code
        self.detail = detail
        self.upstream_status = upstream_status


def config() -> tuple[str, str] | None:
    url = os.environ.get("SUPABASE_URL", "").strip().rstrip("/")
    key = os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "").strip()
    if not url or not key:
        return None
    return url, key


def is_configured() -> bool:
    return config() is not None


def _detail_from_response(resp: httpx.Response) -> str:
    try:
        payload = resp.json()
    except ValueError:
        return ""
    if isinstance(payload, dict):
        for key in ("message", "error_description", "error", "hint", "details"):
            value = payload.get(key)
            if isinstance(value, str) and value.strip():
                return value.strip()[:300]
    return ""


def _error_code_from_response(resp: httpx.Response) -> str:
    try:
        payload = resp.json()
    except ValueError:
        return ""
    if isinstance(payload, dict) and isinstance(payload.get("code"), str):
        return payload["code"]
    return ""


def _http_error(resp: httpx.Response) -> SupabaseAdminError:
    status = resp.status_code
    detail = _detail_from_response(resp)
    code = _error_code_from_response(resp)
    migration_needed = (
        "Migration d'administration non appliquée sur ce projet Supabase : "
        "exécutez supabase/migrations/20261223_admin.sql dans l'éditeur SQL "
        "Supabase, puis réessayez."
    )
    if status == 404 and code == "PGRST202":
        return SupabaseAdminError(502, migration_needed, upstream_status=status)
    if status == 404:
        return SupabaseAdminError(404, "Ressource introuvable dans Supabase.", upstream_status=status)
    if status == 409:
        return SupabaseAdminError(
            409,
            "Conflit : un enregistrement avec cet identifiant existe déjà.",
            upstream_status=status,
        )
    if status in (400, 422):
        if code == "42703" or "does not exist" in detail.lower():
            return SupabaseAdminError(
                422,
                f"{migration_needed} Détail : {detail}" if detail else migration_needed,
                upstream_status=status,
            )
        return SupabaseAdminError(
            422,
            detail or "Données refusées par Supabase.",
            upstream_status=status,
        )
    if status in (401, 403):
        if code == "42501" or "permission denied" in detail.lower():
            return SupabaseAdminError(
                502,
                f"{migration_needed} Détail : {detail}" if detail else migration_needed,
                upstream_status=status,
            )
        return SupabaseAdminError(
            502,
            "Supabase a refusé l'opération côté serveur (clé service_role invalide ou permissions insuffisantes).",
            upstream_status=status,
        )
    return SupabaseAdminError(502, "Erreur Supabase lors de l'opération.", upstream_status=status)


def request(
    method: str,
    path: str,
    *,
    params: dict | None = None,
    json: Any = None,
    prefer: str | None = None,
    timeout: float = 8.0,
) -> Any:
    """Requête PostgREST/Auth côté serveur. `path` commence par `/rest/v1/...`."""
    cfg = config()
    if cfg is None:
        raise SupabaseAdminError(
            503,
            "Supabase n'est pas configuré côté serveur (SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY).",
        )
    url, key = cfg
    if not path.startswith("/"):
        path = "/" + path
    headers = {
        "apikey": key,
        "Authorization": f"Bearer {key}",
        "Content-Type": "application/json",
    }
    if prefer:
        headers["Prefer"] = prefer
    try:
        resp = httpx.request(
            method.upper(),
            f"{url}{path}",
            headers=headers,
            params=params,
            json=json,
            timeout=timeout,
        )
    except httpx.HTTPError:
        raise SupabaseAdminError(502, "Supabase est momentanément indisponible. Réessayez.")

    if resp.is_error:
        raise _http_error(resp)
    if resp.status_code == 204 or not resp.content:
        return None
    try:
        return resp.json()
    except ValueError:
        raise SupabaseAdminError(502, "Réponse invalide de Supabase.")
