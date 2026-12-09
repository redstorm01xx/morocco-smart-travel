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
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "backend"))

from app.providers import get_embedder  # noqa: E402
from app.rag import HashEmbedder, place_text  # noqa: E402


def main() -> int:
    dry_run = "--dry-run" in sys.argv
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
                "metadata": {"name_fr": place["name_fr"], "name_en": place.get("name_en")},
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

    url = os.environ.get("SUPABASE_URL", "").rstrip("/")
    key = os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "")
    if not url or not key:
        print("SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY manquants. "
              "Lancez d'abord avec --dry-run.", file=sys.stderr)
        return 1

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
    resp.raise_for_status()
    print(f"Indexation terminée : {len(rows)} chunks insérés dans pgvector.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
