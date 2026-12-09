# Morocco Smart Travel — Guide touristique intelligent du Maroc

Projet de fin d'année (PFA) 2026-2027. Application mobile de recommandation
touristique pour six villes — Casablanca, Marrakech, Tanger, Fès, Rabat et
Agadir — combinant consultation de lieux, recommandation de lieux similaires
et assistant conversationnel **RAG** personnalisé selon le profil.

Ce dépôt est construit à partir des deux références du dossier `docs/` :
- `docs/Cahier_des_charges_Guide_touristique_Maroc_v3.docx` (exigences F01→F09,
  technologies imposées, contraintes) ;
- `docs/maquette.png.webp` (9 écrans de référence, style sombre).

## Architecture

```
morocco-smart-travel/
├─ docs/                 Cahier des charges + maquette (références)
├─ data/places.json      Document-source structuré des 6 villes (31 lieux, FR+EN)
├─ mobile/               Application Flutter (Android en priorité)
│  └─ assets/places.json Copie du document-source embarquée dans l'app
├─ backend/              API FastAPI (RAG, item-based, démarrage à froid)
│  ├─ app/rag.py         Découpage par lieu, embeddings, recherche /, similarité
│  ├─ app/providers.py   LLM/embeddings distants si clé fournie, sinon repli local
│  └─ scripts/ingest.py  Indexation des chunks dans Supabase/pgvector
└─ supabase/schema.sql   PostgreSQL + pgvector + RLS (profiles, places,
                         document_chunks, favorites, reviews)
```

**Technologies imposées respectées** (§5 du cahier des charges) : Flutter,
Supabase (Auth + PostgreSQL), pgvector, FastAPI (Python). Le LLM et les
embeddings sont **configurables** (« API gratuite ou modèle local, à choisir ») :
provider compatible OpenAI (OpenAI, Groq…) via variables d'environnement,
ou repli local gratuit intégré (embeddings TF-IDF hachés 384 dimensions +
réponse extractive ancrée sur les passages retrouvés).

## Correspondance exigences ↔ implémentation

| Réf. | Exigence | Implémentation |
|---|---|---|
| F01 | Inscription/connexion (Supabase Auth) | Écrans Connexion/Inscription ; `SupabaseAuthService` (supabase_flutter) si `--dart-define` fournis, sinon compte démo local sur l'appareil |
| F02 | Profil de préférences | Écran Préférences initiales + édition depuis le Profil : centres d'intérêt (choix multiples), budget, durée, rythme |
| F03 | Consultation par ville/catégorie | Accueil (sélecteur de ville) + Explorer (recherche, filtres catégorie/tarif, liste photo/nom/note) + Fiche détaillée |
| F04 | Chatbot RAG personnalisé, sources citées | `POST /chat` : chunks par lieu (métadonnées ville/catégorie), recherche cosinus filtrée par ville, profil injecté, réponse limitée aux passages avec citations `[1]…` ; lieux cités cliquables dans l'Assistant |
| F05 | Recommandation item-based | `GET /places/{id}/similar` : similarité cosinus entre embeddings des lieux ; section « Lieux similaires » de la fiche |
| F06 | Suggestions de démarrage à froid | « Suggestions pour vous » sur l'Accueil, scorées depuis les préférences (catégorie, tags, budget, note) ; `POST /cold-start` côté backend |
| F07 | Favoris | Cœur sur cartes/listes/fiche, liste des favoris, filtre par ville, retrait |
| F08 | Avis et notes | Lire/publier sur la fiche (note 1-5 étoiles + commentaire) |
| F09 | Administration | Pas d'écran admin dans la maquette : gestion des lieux et de la base documentaire via le **tableau de bord Supabase** (schéma + `ingest.py` fournis) |

**Écrans de la maquette** (tous implémentés, thème sombre) : Connexion,
Inscription, Préférences initiales, Accueil, Explorer, Assistant, Fiche du
lieu, Favoris, Profil — plus la fiche en plein écran, la navigation par
onglets et le bascule FR/EN depuis le Profil.

**Contraintes §5** : réponse chatbot < 10 s (timeout provider à 8 s côté
backend, repli instantané) ; réponses limitées aux sources ; **consentement
explicite à l'inscription (loi 09-08)** ; interface **français/anglais**.

**Hors périmètre respecté** : pas de RA, de reconnaissance de monuments,
de mode hors-ligne, d'optimisation d'itinéraire ni de paiement. Le bonus
(clustering utilisateurs, reco user-based) reste une perspective.

## Démarrage rapide

### 1. Backend FastAPI (optionnel mais recommandé pour le RAG)

```powershell
cd backend
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements.txt
uvicorn app.main:app --host 127.0.0.1 --port 8000
```

Sans aucune clé, le backend répond en mode local (embeddings 384d +
réponses extractives sourcées). Pour activer un vrai LLM/embeddings,
copier `.env.example` et définir `LLM_API_KEY`, `LLM_BASE_URL`,
`LLM_MODEL`, `EMBEDDING_API_KEY`, `EMBEDDING_MODEL` (format OpenAI-compatible).

Endpoints : `GET /health`, `GET /places`, `GET /places/{id}/similar`,
`POST /chat`, `POST /cold-start`.

Tests : `pip install -r requirements-dev.txt && pytest -q` (9 tests).

### 2. Application Flutter

```powershell
cd mobile
flutter pub get
flutter run
```

Par défaut (aucun `--dart-define`), l'app fonctionne en **mode démo local** :
compte et données (préférences, favoris, avis, historique) sont conservés
sur l'appareil, et l'assistant utilise le moteur local ancré sur les lieux
du guide. Le bandeau des écrans d'authentification et l'indicateur de
l'Accueil signalent cet état.

Avec backend démarré (web/desktop) :

```powershell
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

Sur **émulateur Android**, `127.0.0.1` désigne l'émulateur lui-même :
utiliser `--dart-define=API_BASE_URL=http://10.0.2.2:8000`.

Avec un **projet Supabase** provisionné :

```powershell
flutter run `
  --dart-define=SUPABASE_URL=https://<ref>.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=<clé publique> `
  --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

### 3. Supabase (S2/S3 du planning)

1. Créer le projet sur supabase.com.
2. SQL Editor → exécuter `supabase/schema.sql` (tables, pgvector, RLS,
   fonction `match_document_chunks`).
3. Insérer les lieux de démonstration dans `places` (Table Editor, F09),
   à partir de `data/places.json`.
4. Indexer la base documentaire : `python scripts/ingest.py`
   (variables `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` requises ;
   `--dry-run` pour valider sans écrire).

La dimension du schéma (`vector(384)`) correspond au provider local et aux
modèles type multilingual-MiniLM. Si un modèle d'embeddings distant
(ex. 1536 dimensions) est activé, adapter la dimension dans le schéma.

## Données

`data/places.json` est le document-source structuré (S1) : **31 lieux**
répartis sur les 6 villes, avec description FR/EN, horaires, tarif,
adresse, note, tags et coordonnées approximatives. L'app embarque une
copie dans `mobile/assets/places.json` — **resynchroniser les deux fichiers
après toute modification** des données. Les horaires/tarifs sont indicatifs
pour la démonstration et doivent être validés par l'administrateur (F09).

Les « photos » des lieux sont en mode démo des visuels générés (dégradé aux
couleurs de la ville + icône de catégorie). En production, brancher l'URL
photo stockée dans la table `places` de Supabase.

## État de vérification (environnement de développement)

- `flutter analyze` : aucun problème.
- `flutter test` : 6 tests (recommandations locales, repli RAG, parsing,
  écrans Connexion et bascule Inscription) — verts.
- `flutter build web --release` : réussi.
- Backend : `pytest` 9/9 verts ; test HTTP réel (`/health`, `/chat` sourcé
  sur Fès, `/similar`) OK.
- **Android SDK absent sur la machine de développement** : le projet
  Android est généré et prêt, mais `flutter build apk` n'a pas pu être
  exécuté ici ; la vérification s'est faite via analyze/tests/build web.

## Planning (suivi §6)

- S1 Conception/données : fait (ce dépôt, cahier des charges, maquette, schéma).
- S2 Supabase + Flutter (auth, préférences, consultation) : fait en mode
  démo local + code Supabase prêt à activer avec vos identifiants.
- S3 FastAPI RAG (découpage, embeddings, pgvector) : fait en mode local ;
  indexation pgvector via `ingest.py` dès le projet Supabase créé.
- S4 Personnalisation + item-based + intégration Flutter : fait.
- S5 Favoris, avis, administration, démarrage à froid : fait (admin via
  dashboard Supabase, conformément à la maquette sans écran admin).
- S6 Évaluation, tests, rapport, démonstration : tests automatisés fournis ;
  rapport et soutenance restent à produire.
