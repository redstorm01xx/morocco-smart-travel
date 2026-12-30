-- =====================================================================
-- Morocco Smart Travel — Schéma Supabase (PostgreSQL + pgvector)
-- Cahier des charges : F01 Auth, F02 Préférences, F03 Lieux, F04 RAG
-- (document_chunks + embeddings), F05 Similarité, F07 Favoris, F08 Avis,
-- F09 Administration via le tableau de bord Supabase.
--
-- Application : SQL Editor du projet Supabase (S2 du planning).
-- =====================================================================

create extension if not exists "pgcrypto";
create extension if not exists "vector";

-- ---------------------------------------------------------------------
-- Profils utilisateurs (F01/F02) : une ligne par utilisateur Supabase Auth.
-- Le consentement (loi 09-08) est recueilli à l'inscription dans l'app.
-- ---------------------------------------------------------------------
create table if not exists public.profiles (
    id             uuid primary key references auth.users (id) on delete cascade,
    email          text,
    language       text not null default 'fr' check (language in ('fr', 'en')),
    interests      text[] not null default '{}',
    budget         text check (budget in ('economique', 'intermediaire', 'confort')),
    stay_duration  text check (stay_duration in ('weekend', 'semaine', 'long')),
    rhythm         text check (rhythm in ('detendu', 'equilibre', 'intense')),
    consent_given  boolean not null default false,
    created_at     timestamptz not null default now(),
    updated_at     timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- Lieux touristiques (F03/F09) : gérés depuis le Table Editor Supabase.
-- Données de démonstration : voir data/places.json (55 lieux, 6 villes),
-- chacun avec sa photo réelle Wikimedia Commons (image_url/image_credit,
-- générées par backend/scripts/fetch_place_photos.py).
-- ---------------------------------------------------------------------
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

-- Migration bases existantes (ajout des photos après coup).
alter table public.places add column if not exists image_url text;
alter table public.places add column if not exists image_credit text;

-- ---------------------------------------------------------------------
-- Base documentaire RAG (F04) : un chunk par lieu et par langue,
-- métadonnées ville/catégorie, embedding pgvector.
-- Dimension 384 = provider local TF-IDF haché du backend, compatible avec
-- un modèle local de type multilingual-MiniLM (384d). Si un modèle distant
-- (ex. text-embedding-3-small, 1536d) est activé, changer la dimension ici.
-- Indexation : backend/scripts/ingest.py
-- ---------------------------------------------------------------------
create table if not exists public.document_chunks (
    id         uuid primary key default gen_random_uuid(),
    place_id   text not null references public.places (id) on delete cascade,
    city       text not null,
    category   text not null,
    lang       text not null default 'fr' check (lang in ('fr', 'en')),
    content    text not null,
    metadata   jsonb not null default '{}'::jsonb,
    embedding  vector(384),
    created_at timestamptz not null default now(),
    unique (place_id, lang)
);

create index if not exists document_chunks_embedding_idx
    on public.document_chunks
    using hnsw (embedding vector_cosine_ops);

create index if not exists document_chunks_city_idx
    on public.document_chunks (city, lang);

-- ---------------------------------------------------------------------
-- Favoris (F07) et avis (F08)
-- ---------------------------------------------------------------------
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
-- Recherche vectorielle des passages (F04) : similarité cosinus,
-- filtrée par ville et par langue, retournée avec le lieu source.
-- ---------------------------------------------------------------------
create or replace function public.match_document_chunks(
    query_embedding vector(384),
    match_count     int default 4,
    filter_city     text default null,
    filter_lang     text default 'fr'
)
returns table (
    id         uuid,
    place_id   text,
    city       text,
    category   text,
    lang       text,
    content    text,
    metadata   jsonb,
    similarity double precision
)
language sql
stable
as $$
    select
        dc.id, dc.place_id, dc.city, dc.category, dc.lang,
        dc.content, dc.metadata,
        1 - (dc.embedding <=> query_embedding) as similarity
    from public.document_chunks dc
    where dc.embedding is not null
      and (filter_city is null or dc.city = filter_city)
      and dc.lang = filter_lang
    order by dc.embedding <=> query_embedding
    limit match_count;
$$;

-- ---------------------------------------------------------------------
-- Row Level Security
-- - places / document_chunks : lecture publique, écriture admin uniquement.
-- - profiles / favorites / reviews : l'utilisateur ne voit/modifie que les
--   siennes ; les avis sont lisibles publiquement (fiche lieu).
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

-- ---------------------------------------------------------------------
-- Data API privileges (RLS reste la barrière d'accès aux lignes)
-- ---------------------------------------------------------------------
grant select on public.places, public.document_chunks, public.reviews
    to anon, authenticated;
grant select, insert, update, delete
    on public.profiles, public.favorites, public.reviews to authenticated;

-- Écriture places/chunks (F09) : réservée au rôle service_role côté
-- backend/scripts/ingest.py et aux administrateurs via le dashboard
-- Supabase (qui contourne la RLS). Aucune policy d'écriture publique.
-- L'upsert PostgREST des chunks nécessite SELECT, INSERT et UPDATE.
grant select, insert, update on public.document_chunks to service_role;

-- Administration applicative (F09) : appliquer ensuite la migration
-- supabase/migrations/20261223_admin.sql (rôle app_metadata.role=admin,
-- policies RLS d'écriture admin, colonnes et trigger de modération des avis).
