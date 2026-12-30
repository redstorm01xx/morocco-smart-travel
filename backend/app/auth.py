"""Vérification serveur des jetons Supabase pour l'espace administrateur (F09).

Le rôle administrateur est lu **exclusivement** dans `app_metadata`, un
contexte de confiance que seul le serveur / la clé `service_role` peut
modifier (contrairement à `user_metadata`, modifiable par l'utilisateur).
Le jeton est validé auprès de Supabase Auth (endpoint `/auth/v1/user`) avant
de lire ses revendications : aucune signature n'est décodée à l'aveugle.
"""

from __future__ import annotations

from typing import Any

import httpx
from fastapi import Header, HTTPException

from . import supabase_admin


def _auth_error(status_code: int, code: str, detail: str) -> HTTPException:
    return HTTPException(status_code=status_code, detail=detail, headers={"X-Auth-Error": code})


def _extract_bearer(authorization: str | None) -> str:
    if not authorization:
        raise _auth_error(401, "missing_token", "Authentification requise : jeton Supabase absent.")
    scheme, _, token = authorization.partition(" ")
    if scheme.lower() != "bearer" or not token.strip():
        raise _auth_error(401, "invalid_token", "En-tête Authorization invalide.")
    return token.strip()


def verify_user_token(token: str) -> dict[str, Any]:
    """Valide le jeton auprès de Supabase Auth et renvoie l'utilisateur."""
    cfg = supabase_admin.config()
    if cfg is None:
        raise _auth_error(
            503,
            "unconfigured",
            "Supabase n'est pas configuré côté serveur : impossible de vérifier la session administrateur.",
        )
    url, key = cfg
    try:
        resp = httpx.get(
            f"{url}/auth/v1/user",
            headers={
                "apikey": key,
                "Authorization": f"Bearer {token}",
                "Accept": "application/json",
            },
            timeout=6.0,
        )
    except httpx.HTTPError:
        raise _auth_error(
            502,
            "auth_unavailable",
            "Service d'authentification momentanément indisponible. Réessayez.",
        )

    if resp.status_code in (401, 403):
        raise _auth_error(
            401,
            "invalid_token",
            "Session expirée ou invalide. Reconnectez-vous pour continuer.",
        )
    if resp.is_error:
        raise _auth_error(
            502,
            "auth_unavailable",
            "Supabase Auth a refusé la vérification de la session.",
        )
    try:
        user = resp.json()
    except ValueError:
        raise _auth_error(502, "auth_unavailable", "Réponse d'authentification invalide.")
    if not isinstance(user, dict) or not user.get("id"):
        raise _auth_error(401, "invalid_token", "Session invalide. Reconnectez-vous.")
    return user


def is_admin_claims(user: dict[str, Any]) -> bool:
    """Vrai uniquement si `app_metadata.role == 'admin'`.

    `user_metadata` est volontairement ignoré : c'est un champ que le client
    peut modifier lui-même.
    """
    app_metadata = user.get("app_metadata")
    if not isinstance(app_metadata, dict):
        return False
    return app_metadata.get("role") == "admin"


def require_admin(authorization: str | None = Header(default=None)) -> dict[str, Any]:
    """Dépendance FastAPI : authentifie et exige le rôle administrateur."""
    token = _extract_bearer(authorization)
    user = verify_user_token(token)
    if not is_admin_claims(user):
        raise _auth_error(
            403,
            "forbidden",
            "Accès refusé : ce compte ne possède pas le rôle administrateur.",
        )
    return {
        "id": str(user["id"]),
        "email": str(user.get("email") or ""),
        "role": "admin",
    }
