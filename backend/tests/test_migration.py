"""Vérifications statiques de la migration d'administration et des secrets.

Le comportement réel de la migration et des politiques RLS est vérifié dans un
PostgreSQL jetable par `supabase/tests/admin_rls_test.py` (Docker requis). Les
tests ci-dessous, toujours exécutables, protègent les invariants structurants
contre une régression accidentelle.
"""

from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MIGRATION = ROOT / "supabase" / "migrations" / "20261223_admin.sql"
SCHEMA = ROOT / "supabase" / "schema.sql"
BOOTSTRAP = ROOT / "backend" / "scripts" / "bootstrap_admin.py"
ENV_EXAMPLE = ROOT / "backend" / ".env.example"

TABLES = ("places", "document_chunks", "reviews")
ADMIN_WRITE_POLICIES = (
    ("places_admin_insert", "places"),
    ("places_admin_update", "places"),
    ("places_admin_delete", "places"),
    ("chunks_admin_insert", "document_chunks"),
    ("chunks_admin_update", "document_chunks"),
    ("chunks_admin_delete", "document_chunks"),
    ("reviews_admin_update", "reviews"),
    ("reviews_admin_delete", "reviews"),
)
AUTH_MODERATION_POLICY = ("reviews_read_visible", "reviews")


def _sql_without_comments(path: Path) -> str:
    text = path.read_text(encoding="utf-8")
    return "\n".join(re.sub(r"--.*$", "", line) for line in text.splitlines())


def _policy_body(sql: str, name: str, table: str) -> str:
    match = re.search(
        rf'create policy "{re.escape(name)}" on public\.{table}\b(.*?);',
        sql,
        re.IGNORECASE | re.DOTALL,
    )
    assert match, f'Politique "{name}" absente de la migration ({table}).'
    return " ".join(match.group(1).split()).lower()


def test_is_admin_reads_only_app_metadata() -> None:
    sql = _sql_without_comments(MIGRATION)
    start = sql.index("create or replace function public.is_admin()")
    end = sql.index("revoke all on function public.is_admin()", start)
    body = sql[start:end].lower()

    assert "security definer" in body
    assert "stable" in body
    assert "set search_path = public" in body
    assert "auth.jwt() -> 'app_metadata' ->> 'role'" in body
    assert "= 'admin'" in body
    # user_metadata (modifiable par le client) ne doit jamais être lu.
    assert "user_metadata" not in sql.lower()

    # Fonction non exécutable par PUBLIC, exécutable par les rôles Data API.
    assert (
        "revoke all on function public.is_admin() from public;" in sql.lower()
    )
    assert re.search(
        r"grant execute on function public\.is_admin\(\) to [^;]*authenticated",
        sql,
        re.IGNORECASE,
    )


def test_migration_is_non_destructive_and_idempotent() -> None:
    sql = _sql_without_comments(MIGRATION)
    lowered = sql.lower()

    for statement in (
        "drop table",
        "truncate",
        "drop column",
        "delete from",
        "drop schema",
    ):
        assert statement not in lowered, f"Opération destructive : {statement}"

    for column in ("moderation_status", "moderated_by", "moderated_at"):
        assert re.search(
            rf"add column if not exists {column}\b", lowered
        ), f"Colonne {column} non ajoutée de façon idempotente."
    assert "check (moderation_status in ('visible', 'hidden'))" in lowered

    # Toutes les créations sont précédées d'un drop policy if exists.
    for name, table in (*ADMIN_WRITE_POLICIES, AUTH_MODERATION_POLICY):
        assert (
            f'drop policy if exists "{name}" on public.{table};' in sql
        ), f"La politique {name} n'est pas recréée de façon idempotente."

    assert "drop policy if exists \"reviews_read_public\" on public.reviews;" in sql
    assert "drop trigger if exists reviews_guard_moderation on public.reviews;" in sql
    assert "notify pgrst, 'reload schema';" in lowered


def test_write_policies_are_reserved_to_admins() -> None:
    sql = _sql_without_comments(MIGRATION)

    for name, table in ADMIN_WRITE_POLICIES:
        body = _policy_body(sql, name, table)
        assert "public.is_admin()" in body, f"{name} doit exiger is_admin()."
        assert "using (true)" not in body
        if name.endswith("_insert"):
            assert "for insert with check (public.is_admin())" in body
        elif name.endswith("_update"):
            assert (
                "for update using (public.is_admin()) "
                "with check (public.is_admin())" in body
            )
        elif name.endswith("_delete"):
            assert "for delete using (public.is_admin())" in body

    visible = _policy_body(sql, *AUTH_MODERATION_POLICY)
    assert "for select using" in visible
    assert "moderation_status = 'visible'" in visible
    assert "auth.uid() = user_id" in visible
    assert "public.is_admin()" in visible


def test_review_moderation_trigger_protects_columns() -> None:
    sql = _sql_without_comments(MIGRATION)
    start = sql.index("create or replace function public.guard_review_moderation()")
    end = sql.index("drop trigger if exists reviews_guard_moderation", start)
    body = sql[start:end].lower()

    assert "tg_op = 'insert'" in body
    assert "new.moderation_status := 'visible'" in body
    assert "current_user not in ('authenticated', 'anon')" in body
    assert "if not public.is_admin() then" in body
    for column in ("moderation_status", "moderated_by", "moderated_at"):
        assert f"new.{column} := old.{column};" in body

    assert re.search(
        r"create trigger reviews_guard_moderation\s+"
        r"before insert or update on public\.reviews\s+"
        r"for each row execute function public\.guard_review_moderation\(\);",
        sql,
        re.IGNORECASE,
    )


def test_grants_and_schema_reference() -> None:
    sql = _sql_without_comments(MIGRATION).lower()
    for table in TABLES:
        assert (
            f"grant select, insert, update, delete on public.{table} "
            "to authenticated;"
        ) in sql
        assert (
            f"grant select, insert, update, delete on public.{table} "
            "to service_role;"
        ) in sql
        assert (
            f"grant select on public.places, public.document_chunks, "
            f"public.reviews\n    to anon, authenticated;"
        ) in sql
    assert "grant select on public.profiles to service_role;" in sql

    schema = SCHEMA.read_text(encoding="utf-8")
    assert "supabase/migrations/20261223_admin.sql" in schema


def test_flutter_client_holds_no_server_secret() -> None:
    forbidden = (
        "SUPABASE_SERVICE_ROLE_KEY",
        "service_role",
        "ADMIN_PASSWORD",
        "ADMIN_EMAIL",
        "ADMIN_UPDATE_PASSWORD",
    )
    checked = 0
    for path in (ROOT / "mobile" / "lib").rglob("*.dart"):
        checked += 1
        for lineno, line in enumerate(
            path.read_text(encoding="utf-8").splitlines(), start=1
        ):
            # Les commentaires sont retirés : seule l'exécution compte.
            code = re.sub(r"//.*", "", line)
            for token in forbidden:
                assert token not in code, (
                    f"{path.name}:{lineno} référence un secret serveur ({token})."
                )
    assert checked > 0

    for path in (ROOT / "mobile" / "web").glob("*"):
        if path.is_file() and path.suffix.lower() in (".html", ".js", ".json"):
            text = path.read_text(encoding="utf-8", errors="ignore")
            for token in forbidden:
                assert token not in text, f"{path.name} référence {token}."


def test_bootstrap_admin_script_safety() -> None:
    text = BOOTSTRAP.read_text(encoding="utf-8")

    # Rôle écrit uniquement dans app_metadata.
    assert '"app_metadata": {"role": "admin"}' in text
    assert '"user_metadata"' not in text
    assert "'user_metadata'" not in text
    assert 'merged_meta["role"] = "admin"' in text

    # Les variables sensibles sont lues dans l'environnement / .env local.
    assert 'os.environ.get("ADMIN_EMAIL"' in text
    assert 'os.environ.get("ADMIN_PASSWORD"' in text
    assert 'os.environ.get("SUPABASE_SERVICE_ROLE_KEY"' in text

    # La clé n'est interpolée que dans l'en-tête Authorization.
    lowered = text.lower()
    assert 'f"bearer {key}"' in lowered
    assert lowered.replace("bearer {key}", "").count("{key") == 0

    # Aucune interpolation de mot de passe ni de clé dans les messages.
    assert "{password" not in lowered
    for line in text.splitlines():
        if "print(" in line or "_fail(" in line:
            lower = line.lower()
            assert "password}" not in lower
            assert "{key}" not in lower


def test_env_example_has_no_committed_admin_credentials() -> None:
    lines = ENV_EXAMPLE.read_text(encoding="utf-8").splitlines()
    admin_lines = [
        line for line in lines if re.match(r"^\s*ADMIN_(EMAIL|PASSWORD|UPDATE_PASSWORD)=", line)
    ]
    # Les lignes ADMIN_* sont soit absentes, soit commentées sans valeur.
    for line in admin_lines:
        assert line.lstrip().startswith("#"), line
    assert not any(
        re.match(r"^\s*ADMIN_PASSWORD=\S", line) for line in lines
    )
