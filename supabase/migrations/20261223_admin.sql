-- =====================================================================
-- Morocco Smart Travel — Migration « Administration » (F09)
-- À exécuter APRÈS supabase/schema.sql (et avant ou après seed_places.sql).
--
-- Compatible avec les bases existantes : aucune table n'est supprimée ni
-- vidée, les colonnes sont ajoutées avec des valeurs par défaut sûres.
-- Le script est idempotent (peut être relancé sans erreur).
--
-- Contenu :
-- 1. Fonction public.is_admin() : lit le rôle dans `app_metadata`
--    (revendication de confiance du JWT, non modifiable par l'utilisateur ;
--    `user_metadata` n'est jamais utilisé).
-- 2. Colonnes de modération sur public.reviews + trigger empêchant un
--    utilisateur ordinaire de modifier lui-même l'état de modération.
-- 3. Politiques RLS explicites : lecture publique des lieux/passages,
--    lecture des avis visibles (ou par leur auteur / un admin) ; écriture
--    des lieux, passages RAG et modération/suppression des avis réservée
--    aux administrateurs.
-- 4. Privilèges Data API nécessaires (la RLS reste la barrière d'accès).
-- =====================================================================

-- 1. Rôle administrateur depuis le contexte de confiance serveur ----------
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
    select coalesce(
        (auth.jwt() -> 'app_metadata' ->> 'role') = 'admin',
        false
    );
$$;

revoke all on function public.is_admin() from public;
grant execute on function public.is_admin() to anon, authenticated, service_role;

-- 2. Modération des avis (sans perte de données) ---------------------------
alter table public.reviews
    add column if not exists moderation_status text not null default 'visible';
alter table public.reviews
    add column if not exists moderated_by uuid references auth.users (id) on delete set null;
alter table public.reviews
    add column if not exists moderated_at timestamptz;

do $$
begin
    if not exists (
        select 1
        from pg_constraint
        where conname = 'reviews_moderation_status_check'
          and conrelid = 'public.reviews'::regclass
    ) then
        alter table public.reviews
            add constraint reviews_moderation_status_check
            check (moderation_status in ('visible', 'hidden'));
    end if;
end;
$$;

-- Un utilisateur ne peut ni auto-masquer/afficher son avis ni renseigner
-- les colonnes de modération. Le backend (service_role) et les admins
-- (is_admin()) contournent cette protection.
create or replace function public.guard_review_moderation()
returns trigger
language plpgsql
set search_path = public
as $$
begin
    if tg_op = 'INSERT' then
        new.moderation_status := 'visible';
        new.moderated_by := null;
        new.moderated_at := null;
        return new;
    end if;

    -- service_role / postgres : écritures serveur et table admin autorisées.
    if current_user not in ('authenticated', 'anon') then
        return new;
    end if;

    if not public.is_admin() then
        new.moderation_status := old.moderation_status;
        new.moderated_by := old.moderated_by;
        new.moderated_at := old.moderated_at;
    end if;
    return new;
end;
$$;

drop trigger if exists reviews_guard_moderation on public.reviews;
create trigger reviews_guard_moderation
    before insert or update on public.reviews
    for each row execute function public.guard_review_moderation();

-- 3. Politiques RLS d'administration ---------------------------------------
-- Lieux : lecture publique (déjà créée par schema.sql), écriture admin.
drop policy if exists "places_admin_insert" on public.places;
create policy "places_admin_insert" on public.places
    for insert with check (public.is_admin());

drop policy if exists "places_admin_update" on public.places;
create policy "places_admin_update" on public.places
    for update using (public.is_admin()) with check (public.is_admin());

drop policy if exists "places_admin_delete" on public.places;
create policy "places_admin_delete" on public.places
    for delete using (public.is_admin());

-- Passages RAG : lecture publique (déjà créée par schema.sql), écriture admin.
drop policy if exists "chunks_admin_insert" on public.document_chunks;
create policy "chunks_admin_insert" on public.document_chunks
    for insert with check (public.is_admin());

drop policy if exists "chunks_admin_update" on public.document_chunks;
create policy "chunks_admin_update" on public.document_chunks
    for update using (public.is_admin()) with check (public.is_admin());

drop policy if exists "chunks_admin_delete" on public.document_chunks;
create policy "chunks_admin_delete" on public.document_chunks
    for delete using (public.is_admin());

-- Avis : la lecture publique masque les avis modérés « hidden » ; l'auteur
-- conserve l'accès au sien et l'administrateur voit tout.
drop policy if exists "reviews_read_public" on public.reviews;
drop policy if exists "reviews_read_visible" on public.reviews;
create policy "reviews_read_visible" on public.reviews
    for select using (
        moderation_status = 'visible'
        or auth.uid() = user_id
        or public.is_admin()
    );

drop policy if exists "reviews_own_insert" on public.reviews;
create policy "reviews_own_insert" on public.reviews
    for insert with check (auth.uid() = user_id);

drop policy if exists "reviews_own_update" on public.reviews;
create policy "reviews_own_update" on public.reviews
    for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists "reviews_own_delete" on public.reviews;
create policy "reviews_own_delete" on public.reviews
    for delete using (auth.uid() = user_id);

drop policy if exists "reviews_admin_update" on public.reviews;
create policy "reviews_admin_update" on public.reviews
    for update using (public.is_admin()) with check (public.is_admin());

drop policy if exists "reviews_admin_delete" on public.reviews;
create policy "reviews_admin_delete" on public.reviews
    for delete using (public.is_admin());

-- 4. Privilèges Data API ---------------------------------------------------
-- RLS reste la barrière d'accès aux lignes : ces grants permettent aux
-- administrateurs (authenticated + is_admin()) d'écrire via PostgREST/SDK.
grant select, insert, update, delete on public.places to authenticated;
grant select, insert, update, delete on public.document_chunks to authenticated;
grant select, insert, update, delete on public.reviews to authenticated;

-- service_role : backend d'administration et scripts d'ingestion.
grant select, insert, update, delete on public.places to service_role;
grant select, insert, update, delete on public.document_chunks to service_role;
grant select, insert, update, delete on public.reviews to service_role;
grant select on public.profiles to service_role;
grant select on public.places, public.document_chunks, public.reviews
    to anon, authenticated;

-- Recharge le cache de schéma PostgREST (colonnes de modération visibles).
notify pgrst, 'reload schema';
