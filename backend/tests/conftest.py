"""Isolation des tests : aucun appel réel à un provider externe.

Les variables sont vidées AVANT l'import de `app.main` (qui charge
`backend/.env` sans écraser l'environnement existant). Les tests qui veulent
simuler un provider ou Supabase les redéfinissent explicitement avec
`monkeypatch.setenv`.
"""

import os

for _name in (
    "LLM_API_KEY",
    "EMBEDDING_API_KEY",
    "SUPABASE_URL",
    "SUPABASE_SERVICE_ROLE_KEY",
    "SUPABASE_ANON_KEY",
):
    os.environ[_name] = ""
