-- =====================================================================
-- ATTENTION : fichier de test UNIQUEMENT, à exécuter dans une base
-- PostgreSQL JETABLE (jamais sur un projet Supabase réel).
--
-- Reproduit fidèlement l'état « avant migration » de supabase/schema.sql
-- pour les tables concernées par l'administration (profiles, places,
-- document_chunks, favorites, reviews), avec un schéma `auth` minimal
-- simulant Supabase Auth :
--   * auth.jwt() lit `request.jwt.claims` (comme PostgREST) ;
--   * auth.uid() lit la revendication `sub` ;
--   * rôles anon / authenticated / service_role.
-- L'extension pgvector n'est pas nécessaire : la migration n'y touche pas.
-- =====================================================================

create extension if not exists pgcrypto;

do $$
begin
    if not exists (select 1 from pg_roles where rolname = 'anon') then
        create role anon nologin;
    end if;
    if not exists (select 1 from pg_roles where rolname = 'authenticated') then
        create role authenticated nologin;
    end if;
    if not exists (select 1 from pg_roles where rolname = 'service_role') then
        -- Comme dans Supabase, service_role contourne la RLS (BYPASSRLS).
        create role service_role nologin bypassrls;
    end if;
end;
$$;

create schema if not exists auth;

create table if not exists auth.users (
    id    uuid primary key default gen_random_uuid(),
    email text
);

create or replace function auth.jwt()
returns jsonb
language sql
stable
as $$
    select coalesce(
        nullif(current_setting('request.jwt.claims', true), ''),
        '{}'
    )::jsonb;
$$;

create or replace function auth.uid()
returns uuid
language sql
stable
as $$
    select nullif(auth.jwt() ->> 'sub', '')::uuid;
$$;

grant usage on schema auth to anon, authenticated, service_role;
grant usage on schema public to anon, authenticated, service_role;
grant execute on function auth.jwt() to anon, authenticated, service_role;
grant execute on function auth.uid() to anon, authenticated, service_role;

-- ---------------------------------------------------------------------
-- Tables (sous-ensemble de supabase/schema.sql, mêmes contraintes utiles)
-- ---------------------------------------------------------------------
create table if not exists public.profiles (
    id            uuid primary key references auth.users (id) on delete cascade,
    email         text,
    language      text not null default 'fr' check (language in ('fr', 'en')),
    consent_given boolean not null default false,
    created_at    timestamptz not null default now()
);

create table if not exists public.places (
    id             text primary key,
    name_fr        text not null,
    name_en        text,
    city           text not null check (city in
                     ('Casablanca', 'Marrakech', 'Tanger', 'Fès', 'Rabat', 'Agadir')),
    category       text not null check (category in
                     ('culture', 'nature', 'gastronomie', 'artisanat', 'plage', 'aventure')),
    description_fr text,
    description_en text,
    hours_fr       text,
    hours_en       text,
    price_fr       text,
    price_en       text,
    price_level    int not null default 1 check (price_level between 0 and 3),
    address_fr     text,
    address_en     text,
    rating         numeric(2,1) check (rating between 0 and 5),
    reviews_count  int not null default 0,
    latitude       double precision,
    longitude      double precision,
    tags           text[] not null default '{}',
    image_url      text,
    image_credit   text,
    created_at     timestamptz not null default now()
);

create table if not exists public.document_chunks (
    id         uuid primary key default gen_random_uuid(),
    place_id   text not null references public.places (id) on delete cascade,
    city       text not null,
    category   text not null,
    lang       text not null default 'fr' check (lang in ('fr', 'en')),
    content    text not null,
    metadata   jsonb not null default '{}'::jsonb,
    embedding  text, -- pgvector non installé dans la base de test jetable
    created_at timestamptz not null default now(),
    unique (place_id, lang)
);

create table if not exists public.favorites (
    user_id    uuid not null references auth.users (id) on delete cascade,
    place_id   text not null references public.places (id) on delete cascade,
    created_at timestamptz not null default now(),
    primary key (user_id, place_id)
);

create table if not exists public.reviews (
    id         uuid primary key default gen_random_uuid(),
    user_id    uuid not null references auth.users (id) on delete cascade,
    place_id   text not null references public.places (id) on delete cascade,
    rating     int not null check (rating between 1 and 5),
    comment    text,
    created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- RLS et politiques « avant migration » (identiques à schema.sql)
-- ---------------------------------------------------------------------
alter table public.profiles         enable row level security;
alter table public.places           enable row level security;
alter table public.document_chunks  enable row level security;
alter table public.favorites        enable row level security;
alter table public.reviews          enable row level security;

create policy "places_read_public" on public.places
    for select using (true);
create policy "chunks_read_public" on public.document_chunks
    for select using (true);

create policy "profiles_own_all" on public.profiles
    for all using (auth.uid() = id) with check (auth.uid() = id);

create policy "favorites_own_all" on public.favorites
    for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

create policy "reviews_read_public" on public.reviews
    for select using (true);
create policy "reviews_own_insert" on public.reviews
    for insert with check (auth.uid() = user_id);
create policy "reviews_own_update" on public.reviews
    for update using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "reviews_own_delete" on public.reviews
    for delete using (auth.uid() = user_id);

grant select on public.places, public.document_chunks, public.reviews
    to anon, authenticated;
grant select, insert, update, delete
    on public.profiles, public.favorites, public.reviews to authenticated;
grant select, insert, update on public.document_chunks to service_role;

-- ---------------------------------------------------------------------
-- Jeu de données minimal
-- ---------------------------------------------------------------------
insert into auth.users (id, email) values
    ('00000000-0000-0000-0000-000000000001', 'admin@example.test'),
    ('00000000-0000-0000-0000-000000000002', 'voyageur1@example.test'),
    ('00000000-0000-0000-0000-000000000003', 'voyageur2@example.test')
on conflict (id) do nothing;

insert into public.places (id, name_fr, name_en, city, category, description_fr)
values
    ('jardin-majorelle', 'Jardin Majorelle', 'Majorelle Garden', 'Marrakech', 'nature',
     'Jardin bleu et jaune.'),
    ('plage-agadir', 'Plage d''Agadir', 'Agadir Beach', 'Agadir', 'plage',
     'Grande plage de sable.')
on conflict (id) do nothing;

insert into public.document_chunks (place_id, city, category, lang, content)
values
    ('jardin-majorelle', 'Marrakech', 'nature', 'fr',
     'Le Jardin Majorelle est un jardin botanique et artistique à Marrakech.')
on conflict (place_id, lang) do nothing;

-- Avis existants (créés par les voyageurs, avant modération) :
--   * avis 1 : voyageur1, visible
--   * avis 2 : voyageur2, visible (sera masqué par un admin dans les tests)
insert into public.profiles (id, email) values
    ('00000000-0000-0000-0000-000000000001', 'admin@example.test'),
    ('00000000-0000-0000-0000-000000000002', 'voyageur1@example.test'),
    ('00000000-0000-0000-0000-000000000003', 'voyageur2@example.test')
on conflict (id) do nothing;

insert into public.reviews (id, user_id, place_id, rating, comment) values
    ('10000000-0000-0000-0000-000000000001',
     '00000000-0000-0000-0000-000000000002', 'jardin-majorelle', 5,
     'Avis du voyageur 1.'),
    ('10000000-0000-0000-0000-000000000002',
     '00000000-0000-0000-0000-000000000003', 'jardin-majorelle', 2,
     'Avis du voyageur 2.');
