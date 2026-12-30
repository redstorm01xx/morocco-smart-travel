#!/usr/bin/env python3
"""Test d'intégration de la migration d'administration et des politiques RLS.

Ce script démarre un conteneur PostgreSQL JETABLE (image `postgres:16`),
reconstruit un schéma `auth` minimal simulant Supabase Auth
(`supabase/tests/00_auth_stub.sql`), applique deux fois la migration
`supabase/migrations/20261223_admin.sql` (idempotence), puis vérifie :

* `public.is_admin()` lit uniquement `app_metadata` (jamais `user_metadata`) ;
* un utilisateur ordinaire ne peut ni créer/modifier/supprimer des lieux ou
  des passages RAG, ni modifier l'état de modération d'un avis ;
* les administrateurs (app_metadata.role = admin) et `service_role` peuvent
  gérer lieux, passages et avis ;
* un avis masqué disparaît de la lecture publique (anon, autres utilisateurs)
  mais reste visible par son auteur et par un administrateur.

Prérequis : Docker disponible avec l'image `postgres:16` (ou `MST_PG_IMAGE`).
Usage : `python supabase/tests/admin_rls_test.py` (depuis n'importe où).
Aucune connexion à un projet Supabase réel n'est effectuée.
"""

from __future__ import annotations

import json
import os
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
STUB = ROOT / "supabase" / "tests" / "00_auth_stub.sql"
MIGRATION = ROOT / "supabase" / "migrations" / "20261223_admin.sql"
IMAGE = os.environ.get("MST_PG_IMAGE", "postgres:16")
PSQL = [
    "psql", "-X", "-q", "-t", "-A", "-v", "ON_ERROR_STOP=1",
    "-U", "postgres", "-d", "mst_test",
]

U_ADMIN = "00000000-0000-0000-0000-000000000001"
U_TRAVELER1 = "00000000-0000-0000-0000-000000000002"
U_TRAVELER2 = "00000000-0000-0000-0000-000000000003"
REVIEW1 = "10000000-0000-0000-0000-000000000001"
REVIEW2 = "10000000-0000-0000-0000-000000000002"

ADMIN = {"sub": U_ADMIN, "role": "authenticated",
         "app_metadata": {"role": "admin"}}
# Un utilisateur ordinaire qui tente de se donner le rôle admin via
# user_metadata (revendication modifiable par le client) : doit être refusé.
TRAVELER1 = {"sub": U_TRAVELER1, "role": "authenticated",
             "app_metadata": {}, "user_metadata": {"role": "admin"}}
TRAVELER2 = {"sub": U_TRAVELER2, "role": "authenticated",
             "app_metadata": {}, "user_metadata": {}}
ANON = {"role": "anon"}
SERVICE = {"role": "service_role"}


class Runner:
    def __init__(self, container: str) -> None:
        self.container = container
        self.passed = 0
        self.failed: list[str] = []

    def sql(self, statement: str) -> tuple[int, str, str]:
        proc = subprocess.run(
            [
                "docker", "exec", "-i", "-e", "PGCLIENTENCODING=UTF8",
                self.container, *PSQL,
            ],
            input=statement.encode("utf-8"),
            capture_output=True,
            timeout=60,
        )
        return (
            proc.returncode,
            proc.stdout.decode("utf-8", "replace").strip(),
            proc.stderr.decode("utf-8", "replace").strip(),
        )

    def as_role(
        self, role: str, claims: dict, body: str, *, commit: bool = False
    ) -> tuple[int, str, str]:
        payload = json.dumps(claims, separators=(",", ":"))
        return self.sql(
            "begin;\n"
            f"set local role {role};\n"
            f"set local request.jwt.claims = '{payload}';\n"
            f"{body}\n"
            f"{'commit' if commit else 'rollback'};\n"
        )

    def check(self, name: str, condition: bool, detail: str = "") -> None:
        if condition:
            self.passed += 1
            print(f"  OK   {name}")
        else:
            self.failed.append(name)
            print(f"  FAIL {name} {detail}")

    def expect_output(self, name: str, role: str, claims: dict, body: str,
                      expected: str, *, commit: bool = False) -> None:
        code, out, err = self.as_role(role, claims, body, commit=commit)
        self.check(
            name,
            code == 0 and out == expected,
            f"(attendu {expected!r}, obtenu {out!r}, rc={code}, err={err.splitlines()[-1:]})",
        )

    def expect_denied(self, name: str, role: str, claims: dict, body: str,
                      needle: str) -> None:
        code, out, err = self.as_role(role, claims, body)
        self.check(
            name,
            code != 0 and needle.lower() in err.lower() and out == "",
            f"(rc={code}, out={out!r}, err={err.splitlines()[-1:]})",
        )


def start_container(name: str) -> None:
    subprocess.run(
        [
            "docker", "run", "-d", "--rm", "--name", name,
            "-e", "POSTGRES_PASSWORD=postgres",
            "-e", "POSTGRES_DB=mst_test",
            IMAGE,
        ],
        check=True,
        capture_output=True,
    )
    deadline = time.time() + 45
    while time.time() < deadline:
        ready = subprocess.run(
            [
                "docker", "exec", name,
                "pg_isready", "-U", "postgres", "-d", "mst_test",
            ],
            capture_output=True,
        )
        if ready.returncode == 0:
            return
        time.sleep(0.5)
    raise RuntimeError("PostgreSQL n'a pas démarré dans les délais.")


def stop_container(name: str) -> None:
    subprocess.run(["docker", "rm", "-f", name], capture_output=True)


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    container = f"mst-admin-rls-test-{os.getpid()}"
    print(f"Conteneur jetable : {container} ({IMAGE})")
    try:
        start_container(container)
    except Exception as exc:  # docker absent, image indisponible…
        print(f"Impossible de démarrer PostgreSQL de test : {exc}")
        return 2

    try:
        runner = Runner(container)

        # --- Mise en place du schéma « avant migration » + données ----------
        code, out, err = runner.sql(STUB.read_text(encoding="utf-8"))
        if code != 0:
            print("Échec du chargement du schéma de test :\n" + err)
            return 2
        print("\n[1] Application de la migration")
        migration = MIGRATION.read_text(encoding="utf-8")
        code, out, err = runner.sql(migration)
        runner.check("migration appliquée sans erreur", code == 0, err[-500:])
        if code != 0:
            return 1
        code, out, err = runner.sql(migration)
        runner.check("migration idempotente (seconde exécution)", code == 0,
                     err[-500:])
        runner.expect_output(
            "données existantes conservées (2 avis, 2 lieux, 1 passage)",
            "authenticated", ADMIN,
            "select (select count(*) from public.reviews) || '|' || "
            "(select count(*) from public.places) || '|' || "
            "(select count(*) from public.document_chunks);",
            "2|2|1",
        )

        print("\n[2] Fonction is_admin() : app_metadata uniquement")
        runner.expect_output(
            "admin (app_metadata.role=admin) reconnu", "authenticated", ADMIN,
            "select public.is_admin();", "t",
        )
        runner.expect_output(
            "user_metadata.role=admin ignoré", "authenticated", TRAVELER1,
            "select public.is_admin();", "f",
        )
        runner.expect_output(
            "utilisateur ordinaire refusé", "authenticated", TRAVELER2,
            "select public.is_admin();", "f",
        )
        runner.expect_output("anon refusé", "anon", ANON,
                             "select public.is_admin();", "f")
        code, out, err = runner.sql(
            "select prosecdef::text || '|' || "
            "coalesce(array_to_string(proconfig, ','), '') || '|' || "
            "(position('app_metadata' in prosrc) > 0)::text || '|' || "
            "(position('user_metadata' in prosrc) > 0)::text "
            "from pg_proc where proname = 'is_admin';"
        )
        runner.check(
            "is_admin : security definer, search_path fixé, app_metadata seul",
            code == 0 and out == "true|search_path=public|true|false",
            f"(obtenu {out!r})",
        )

        print("\n[3] Lieux : lecture publique, écriture réservée aux admins")
        runner.expect_output(
            "anon lit les lieux", "anon", ANON,
            "select count(*) from public.places;", "2",
        )
        runner.expect_output(
            "utilisateur ordinaire : UPDATE lieux = 0 ligne",
            "authenticated", TRAVELER1,
            "with u as (update public.places set name_fr = 'pirate' "
            "where id = 'jardin-majorelle' returning 1) select count(*) from u;",
            "0",
        )
        runner.expect_output(
            "utilisateur ordinaire : DELETE lieu = 0 ligne",
            "authenticated", TRAVELER1,
            "with d as (delete from public.places "
            "where id = 'jardin-majorelle' returning 1) select count(*) from d;",
            "0",
        )
        runner.expect_denied(
            "utilisateur ordinaire : INSERT lieu refusé",
            "authenticated", TRAVELER1,
            "insert into public.places (id, name_fr, city, category) "
            "values ('pirate', 'Pirate', 'Fès', 'culture');",
            "row-level security policy",
        )
        runner.expect_denied(
            "anon : INSERT lieu refusé", "anon", ANON,
            "insert into public.places (id, name_fr, city, category) "
            "values ('pirate', 'Pirate', 'Fès', 'culture');",
            "permission denied",
        )
        runner.expect_output(
            "admin : INSERT lieu autorisé", "authenticated", ADMIN,
            "insert into public.places (id, name_fr, city, category) "
            "values ('lieu-admin', 'Lieu admin', 'Rabat', 'culture') "
            "returning id;",
            "lieu-admin",
        )
        runner.expect_output(
            "admin : UPDATE lieu autorisé", "authenticated", ADMIN,
            "update public.places set name_fr = 'Jardin Majorelle (admin)' "
            "where id = 'jardin-majorelle' returning name_fr;",
            "Jardin Majorelle (admin)",
        )
        runner.expect_output(
            "admin : DELETE lieu autorisé", "authenticated", ADMIN,
            "delete from public.places where id = 'plage-agadir' returning id;",
            "plage-agadir",
        )

        print("\n[4] Passages RAG : lecture publique, écriture réservée aux admins")
        runner.expect_denied(
            "anon : INSERT passage refusé", "anon", ANON,
            "insert into public.document_chunks (place_id, city, category, lang, content) "
            "values ('jardin-majorelle', 'Marrakech', 'nature', 'en', 'Pirate chunk.');",
            "permission denied",
        )
        runner.expect_denied(
            "utilisateur ordinaire : INSERT passage refusé",
            "authenticated", TRAVELER1,
            "insert into public.document_chunks (place_id, city, category, lang, content) "
            "values ('jardin-majorelle', 'Marrakech', 'nature', 'en', 'Pirate chunk.');",
            "row-level security policy",
        )
        runner.expect_output(
            "utilisateur ordinaire : UPDATE passage = 0 ligne",
            "authenticated", TRAVELER1,
            "with u as (update public.document_chunks set content = 'pirate' "
            "returning 1) select count(*) from u;",
            "0",
        )
        runner.expect_output(
            "utilisateur ordinaire : DELETE passage = 0 ligne",
            "authenticated", TRAVELER1,
            "with d as (delete from public.document_chunks returning 1) "
            "select count(*) from d;",
            "0",
        )
        runner.expect_output(
            "admin : INSERT passage autorisé", "authenticated", ADMIN,
            "insert into public.document_chunks (place_id, city, category, lang, content) "
            "values ('jardin-majorelle', 'Marrakech', 'nature', 'en', 'Majorelle garden.') "
            "returning place_id || '|' || lang;",
            "jardin-majorelle|en",
            commit=True,
        )
        runner.expect_output(
            "admin : UPDATE passage autorisé", "authenticated", ADMIN,
            "update public.document_chunks set content = 'Contenu corrigé.' "
            "where lang = 'en' returning content;",
            "Contenu corrigé.",
            commit=True,
        )
        runner.expect_output(
            "admin : DELETE passage autorisé", "authenticated", ADMIN,
            "delete from public.document_chunks where lang = 'en' returning lang;",
            "en",
            commit=True,
        )

        print("\n[5] Avis : modération réservée aux admins, lecture filtrée")
        runner.expect_output(
            "admin : masque l'avis 2 (statut + traçabilité)",
            "authenticated", ADMIN,
            f"update public.reviews set moderation_status = 'hidden', "
            f"moderated_by = '{U_ADMIN}', moderated_at = now() "
            f"where id = '{REVIEW2}' "
            f"returning moderation_status || '|' || moderated_by;",
            f"hidden|{U_ADMIN}",
            commit=True,
        )
        runner.expect_output(
            "utilisateur ordinaire : UPDATE avis d'autrui = 0 ligne",
            "authenticated", TRAVELER1,
            f"with u as (update public.reviews set comment = 'pirate' "
            f"where id = '{REVIEW2}' returning 1) select count(*) from u;",
            "0",
        )
        runner.expect_output(
            "utilisateur ordinaire : DELETE avis d'autrui = 0 ligne",
            "authenticated", TRAVELER1,
            f"with d as (delete from public.reviews where id = '{REVIEW2}' "
            f"returning 1) select count(*) from d;",
            "0",
        )
        runner.expect_output(
            "utilisateur ordinaire : masquer son propre avis est neutralisé",
            "authenticated", TRAVELER2,
            f"update public.reviews set moderation_status = 'hidden', "
            f"moderated_by = '{U_TRAVELER2}', moderated_at = now(), "
            f"comment = 'Avis modifié par son auteur.' "
            f"where id = '{REVIEW2}' "
            f"returning comment || '|' || moderation_status || '|' || "
            f"coalesce(moderated_by::text, '-');",
            f"Avis modifié par son auteur.|hidden|{U_ADMIN}",
        )
        runner.expect_output(
            "utilisateur ordinaire : INSERT avis avec statut hidden neutralisé",
            "authenticated", TRAVELER1,
            f"insert into public.reviews (user_id, place_id, rating, comment, "
            f"moderation_status, moderated_by) values "
            f"('{U_TRAVELER1}', 'jardin-majorelle', 4, 'Nouvel avis', 'hidden', "
            f"'{U_ADMIN}') "
            f"returning moderation_status || '|' || coalesce(moderated_by::text, '-');",
            "visible|-",
        )
        runner.expect_denied(
            "utilisateur ordinaire : INSERT avis au nom d'autrui refusé",
            "authenticated", TRAVELER1,
            f"insert into public.reviews (user_id, place_id, rating, comment) "
            f"values ('{U_TRAVELER2}', 'jardin-majorelle', 1, 'Faux avis');",
            "row-level security policy",
        )
        runner.expect_denied(
            "anon : INSERT avis refusé", "anon", ANON,
            f"insert into public.reviews (user_id, place_id, rating, comment) "
            f"values ('{U_TRAVELER1}', 'jardin-majorelle', 1, 'Faux avis');",
            "permission denied",
        )
        runner.expect_output(
            "anon : ne voit que l'avis visible", "anon", ANON,
            "select string_agg(id::text, ',' order by id) from public.reviews;",
            REVIEW1,
        )
        runner.expect_output(
            "autre utilisateur : ne voit pas l'avis masqué",
            "authenticated", TRAVELER1,
            "select string_agg(id::text, ',' order by id) from public.reviews;",
            REVIEW1,
        )
        runner.expect_output(
            "auteur : voit son avis masqué en plus du visible",
            "authenticated", TRAVELER2,
            "select string_agg(id::text, ',' order by id) from public.reviews;",
            f"{REVIEW1},{REVIEW2}",
        )
        runner.expect_output(
            "admin : voit tous les avis", "authenticated", ADMIN,
            "select string_agg(id::text, ',' order by id) from public.reviews;",
            f"{REVIEW1},{REVIEW2}",
        )
        runner.expect_output(
            "admin : rétablit l'avis 2", "authenticated", ADMIN,
            f"update public.reviews set moderation_status = 'visible', "
            f"moderated_at = now() where id = '{REVIEW2}' "
            f"returning moderation_status;",
            "visible",
            commit=True,
        )
        runner.expect_output(
            "admin : supprime un avis", "authenticated", ADMIN,
            f"delete from public.reviews where id = '{REVIEW1}' returning id;",
            REVIEW1,
            commit=True,
        )
        runner.expect_output(
            "le visiteur ne voit plus l'avis supprimé", "anon", ANON,
            "select count(*) from public.reviews;",
            "1",
        )
        runner.expect_output(
            "service_role : modération autorisée (trigger contourné)",
            "service_role", SERVICE,
            f"update public.reviews set moderation_status = 'hidden' "
            f"where id = '{REVIEW2}' returning moderation_status;",
            "hidden",
        )
    finally:
        stop_container(container)

    total = runner.passed + len(runner.failed)
    print(f"\n{runner.passed}/{total} vérifications réussies.")
    if runner.failed:
        print("Échecs :")
        for name in runner.failed:
            print(f"  - {name}")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
