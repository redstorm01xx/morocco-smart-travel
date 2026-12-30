"""Indexation des chunks dans Supabase/pgvector (étape S3 du planning).

Usage (depuis le dossier backend/, après avoir créé le projet Supabase et
appliqué supabase/schema.sql) :

    python -m scripts.ingest --dry-run          # affiche les chunks sans écrire
    python scripts/ingest.py                    # insère dans document_chunks

Variables requises pour l'écriture : SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY.
La dimension des embeddings doit correspondre à la colonne
`document_chunks.embedding` (384 par défaut avec le provider local ;
adapter le schéma si un modèle d'embeddings distant est utilisé).
"""

import json
import os
import re
import sys
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "backend"))


def _load_backend_env() -> None:
    """Load simple KEY=VALUE entries from backend/.env without overriding shell vars."""
    env_path = Path(__file__).resolve().parents[1] / ".env"
    if not env_path.is_file():
        return

    for line_number, raw_line in enumerate(
        env_path.read_text(encoding="utf-8-sig").splitlines(), start=1
    ):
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
        os.environ.setdefault(name, value)


_load_backend_env()


from app.providers import get_embedder  # noqa: E402
from app.rag import HashEmbedder, place_text  # noqa: E402


def main() -> int:
    dry_run = "--dry-run" in sys.argv
    url = os.environ.get("SUPABASE_URL", "").strip().rstrip("/")
    key = os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "").strip()
    if not dry_run:
        parsed_url = urlsplit(url)
        if parsed_url.scheme not in ("http", "https") or not parsed_url.netloc:
            print(
                "SUPABASE_URL invalide dans backend/.env : utilisez l'URL complète "
                "du projet, au format https://<project-ref>.supabase.co.",
                file=sys.stderr,
            )
            return 1
        if not key:
            print(
                "SUPABASE_SERVICE_ROLE_KEY manquante dans backend/.env.",
                file=sys.stderr,
            )
            return 1

    places = json.loads((ROOT / "data" / "places.json").read_text(encoding="utf-8"))
    embedder = get_embedder()
    texts = []
    rows = []
    for place in places:
        for lang in ("fr", "en"):
            text = place_text(place, lang)
            texts.append(text)
            rows.append({
                "place_id": place["id"],
                "city": place["city"],
                "category": place["category"],
                "lang": lang,
                "content": text,
                "metadata": {
                    "name_fr": place["name_fr"],
                    "name_en": place.get("name_en"),
                    "image_url": place.get("image_url", ""),
                    "image_credit": place.get("image_credit", ""),
                },
            })
    if isinstance(embedder, HashEmbedder):
        embedder.fit(texts)
    for row, text in zip(rows, texts):
        row["embedding"] = embedder.embed(text)

    dims = {len(r["embedding"]) for r in rows}
    print(f"{len(rows)} chunks générés, dimension(s) : {sorted(dims)}")
    if dry_run:
        print("Mode --dry-run : aucune écriture.")
        return 0

    import httpx

    resp = httpx.post(
        f"{url}/rest/v1/document_chunks",
        headers={
            "apikey": key,
            "Authorization": f"Bearer {key}",
            "Content-Type": "application/json",
            "Prefer": "resolution=merge-duplicates",
        },
        json=rows,
        timeout=30,
    )
    if resp.is_error:
        print(
            f"Supabase a refusé l'indexation (HTTP {resp.status_code}). "
            "Détail retourné par l'API :",
            file=sys.stderr,
        )
        print(resp.text, file=sys.stderr)
        return 1
    print(f"Indexation terminée : {len(rows)} chunks insérés dans pgvector.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
