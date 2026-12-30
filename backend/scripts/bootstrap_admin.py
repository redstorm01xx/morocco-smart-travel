"""Création / promotion du compte administrateur (F09).

Le rôle administrateur est porté par `app_metadata.role = "admin"`, un
contexte de confiance serveur (jamais `user_metadata`). Ce script utilise la
clé `service_role` uniquement côté serveur, via l'API Admin de Supabase Auth.

Les identifiants ne sont jamais codés dans le dépôt ni affichés : ils sont lus
dans des variables d'environnement non commitées (shell ou backend/.env,
ignoré par Git) :

    ADMIN_EMAIL=...            (obligatoire, adresse e-mail du compte admin)
    ADMIN_PASSWORD=...         (obligatoire, 8 caractères minimum)
    ADMIN_UPDATE_PASSWORD=1    (optionnel : réinitialise le mot de passe d'un
                                compte existant avec ADMIN_PASSWORD)

Usage (depuis backend/) :

    python scripts/bootstrap_admin.py --dry-run   # vérifie la configuration
    python scripts/bootstrap_admin.py             # crée ou promeut le compte

Comportement :
- compte inexistant : création via Supabase Auth Admin avec e-mail déjà
  confirmé et `app_metadata.role = "admin"` ;
- compte existant : fusion de `app_metadata` pour ajouter `role = "admin"`
  sans toucher au mot de passe (sauf ADMIN_UPDATE_PASSWORD=1).

Après une promotion, une session déjà ouverte doit se reconnecter pour que
le nouveau jeton porte le rôle. Le script n'affiche jamais les valeurs de
ADMIN_EMAIL / ADMIN_PASSWORD ni la clé service_role.
"""

from __future__ import annotations

import os
import re
import sys
from pathlib import Path
from urllib.parse import urlsplit

import httpx

ROOT = Path(__file__).resolve().parents[2]
ENV_PATH = Path(__file__).resolve().parents[1] / ".env"


def _load_backend_env() -> None:
    """Charge backend/.env sans écraser les variables déjà définies."""
    if not ENV_PATH.is_file():
        return
    for raw_line in ENV_PATH.read_text(encoding="utf-8-sig").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("export "):
            line = line[7:].lstrip()
        if "=" not in line:
            continue
        name, value = line.split("=", 1)
        name = name.strip()
        if not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", name):
            continue
        value = value.strip()
        if len(value) >= 2 and value[0] == value[-1] and value[0] in ("'", '"'):
            value = value[1:-1]
        else:
            value = value.split(" #", 1)[0].rstrip()
        # Les variables déjà présentes dans le shell restent prioritaires.
        if name in os.environ:
            continue
        os.environ[name] = value


_load_backend_env()

_EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")


def _fail(message: str) -> int:
    print(message, file=sys.stderr)
    return 1


def _error_detail(resp: httpx.Response) -> str:
    """Message d'erreur sûr (jamais la requête ni les identifiants)."""
    try:
        payload = resp.json()
    except ValueError:
        return ""
    if not isinstance(payload, dict):
        return ""
    for key in ("error_description", "msg", "message", "error_code", "error"):
        value = payload.get(key)
        if isinstance(value, str) and value.strip():
            return value.strip()[:200]
    return ""


def _headers(key: str) -> dict[str, str]:
    return {
        "apikey": key,
        "Authorization": f"Bearer {key}",
        "Content-Type": "application/json",
        "Accept": "application/json",
    }


def _find_user_by_email(
    client: httpx.Client, url: str, key: str, email: str
) -> dict | None:
    target = email.strip().lower()
    for page in range(1, 51):
        resp = client.get(
            f"{url}/auth/v1/admin/users",
            headers=_headers(key),
            params={"page": page, "per_page": 1000},
        )
        if resp.is_error:
            raise RuntimeError(
                f"Supabase Auth a refusé la liste des comptes (HTTP {resp.status_code}) "
                f"{_error_detail(resp)}".strip()
            )
        try:
            payload = resp.json()
        except ValueError as exc:
            raise RuntimeError("Réponse Supabase Auth invalide.") from exc
        users = payload.get("users", payload) if isinstance(payload, dict) else payload
        if not isinstance(users, list) or not users:
            return None
        for user in users:
            if not isinstance(user, dict):
                continue
            if str(user.get("email") or "").strip().lower() == target:
                return user
        if len(users) < 1000:
            return None
    return None


def main() -> int:
    dry_run = "--dry-run" in sys.argv
    email = os.environ.get("ADMIN_EMAIL", "").strip()
    password = os.environ.get("ADMIN_PASSWORD", "")
    update_password = os.environ.get("ADMIN_UPDATE_PASSWORD", "").strip().lower() in (
        "1", "true", "yes", "oui",
    )
    url = os.environ.get("SUPABASE_URL", "").strip().rstrip("/")
    key = os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "").strip()

    if not email or not _EMAIL_RE.fullmatch(email):
        return _fail(
            "ADMIN_EMAIL est absent ou invalide. Définissez-le dans votre shell "
            "ou dans backend/.env (fichier non commité)."
        )
    if len(password) < 8:
        return _fail(
            "ADMIN_PASSWORD est absent ou trop court (8 caractères minimum). "
            "Définissez-le dans votre shell ou dans backend/.env (non commité)."
        )
    parsed = urlsplit(url)
    if parsed.scheme not in ("http", "https") or not parsed.netloc:
        return _fail(
            "SUPABASE_URL est absent ou invalide (attendu : https://<ref>.supabase.co)."
        )
    if not key:
        return _fail("SUPABASE_SERVICE_ROLE_KEY est absente de backend/.env ou du shell.")

    if dry_run:
        print(
            "Configuration complète : variables d'environnement présentes et valides. "
            "Mode --dry-run : aucune écriture."
        )
        return 0

    try:
        with httpx.Client(timeout=15.0) as client:
            user = _find_user_by_email(client, url, key, email)
            if user is None:
                resp = client.post(
                    f"{url}/auth/v1/admin/users",
                    headers=_headers(key),
                    json={
                        "email": email,
                        "password": password,
                        "email_confirm": True,
                        "app_metadata": {"role": "admin"},
                    },
                )
                if resp.is_error:
                    return _fail(
                        f"Création du compte administrateur refusée (HTTP {resp.status_code}) "
                        f"{_error_detail(resp)}".strip()
                    )
                created = resp.json() if resp.content else {}
                user_id = created.get("id", "") if isinstance(created, dict) else ""
                print(
                    "Compte administrateur créé (e-mail confirmé, rôle "
                    f"app_metadata=admin, id={user_id or 'inconnu'})."
                )
                return 0

            user_id = str(user.get("id") or "")
            if not user_id:
                return _fail("Compte existant sans identifiant : opération abandonnée.")
            current_meta = user.get("app_metadata")
            merged_meta = dict(current_meta) if isinstance(current_meta, dict) else {}
            already_admin = merged_meta.get("role") == "admin"
            merged_meta["role"] = "admin"
            payload: dict = {"app_metadata": merged_meta}
            if update_password:
                payload["password"] = password
            resp = client.put(
                f"{url}/auth/v1/admin/users/{user_id}",
                headers=_headers(key),
                json=payload,
            )
            if resp.is_error:
                return _fail(
                    f"Mise à jour du compte administrateur refusée (HTTP {resp.status_code}) "
                    f"{_error_detail(resp)}".strip()
                )
            if already_admin and not update_password:
                print(
                    "Le compte existe déjà avec le rôle app_metadata=admin : aucune "
                    "modification nécessaire."
                )
            else:
                details = []
                details.append("rôle app_metadata=admin déjà présent" if already_admin
                               else "rôle app_metadata=admin attribué")
                if update_password:
                    details.append("mot de passe mis à jour")
                else:
                    details.append("mot de passe inchangé")
                print(f"Compte existant mis à jour ({', '.join(details)}, id={user_id}).")
            return 0
    except httpx.HTTPError:
        return _fail("Supabase est injoignable. Vérifiez SUPABASE_URL et votre connexion.")
    except RuntimeError as exc:
        return _fail(str(exc))


if __name__ == "__main__":
    raise SystemExit(main())
