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
├─ data/places.json      Document-source structuré des 6 villes (55 lieux, FR+EN, photos)
├─ mobile/               Application Flutter (Android en priorité)
│  ├─ assets/places.json Copie du document-source embarquée dans l'app
│  └─ assets/images/places/ Photo réelle de chaque lieu (JPG embarqués)
├─ backend/              API FastAPI (RAG, item-based, démarrage à froid, admin)
│  ├─ app/rag.py         Découpage par lieu, embeddings, recherche /, similarité
│  ├─ app/conversation.py Intentions, historique récent, suivi, garde tourisme
│  ├─ app/providers.py   LLM/embeddings distants si clé fournie, sinon repli local
│  ├─ app/auth.py        Vérification du jeton Supabase + rôle app_metadata admin
│  ├─ app/admin.py       API d'administration (lieux, passages RAG, avis)
│  ├─ app/supabase_admin.py Client PostgREST service_role (backend uniquement)
│  ├─ scripts/ingest.py  Indexation des chunks dans Supabase/pgvector
│  ├─ scripts/bootstrap_admin.py Création/promotion du compte administrateur
│  └─ tests/             Tests pytest (conversation, admin, migration, API)
├─ supabase/
│  ├─ schema.sql         PostgreSQL + pgvector + RLS (profiles, places,
│  │                      document_chunks, favorites, reviews)
│  ├─ migrations/20261223_admin.sql  Rôle admin, RLS d'écriture, modération avis
│  └─ tests/             Test RLS réel dans un PostgreSQL jetable (Docker)
└─ mobile/               Application Flutter (dont écrans d'administration F09)
```

**Assistant conversationnel** : `POST /chat` reçoit la question, le profil
(séparé) et un historique récent borné (`history`, rôles `user`/`assistant`).
Le moteur d'intentions (`backend/app/conversation.py`, miroir Dart dans
`mobile/lib/services/chat_intent_engine.dart` pour le repli hors-ligne)
distingue salutation, présentation (« je m'appelle Rayane »), rappel de
prénom, remerciement, au revoir, question sur l'assistant, question de suivi
(« et les horaires ? ») et question touristique/factuelle sur le Maroc. Seule
cette dernière (ou son suivi) interroge le RAG ; un échange conversationnel
ne renvoie ni lieu ni fausse citation. La langue choisie dans l'application
est respectée pour les réponses générées localement.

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
| F04 | Chatbot RAG personnalisé, sources citées | `POST /chat` conversationnel (historique récent, intentions, suivi) : chunks par lieu, recherche cosinus filtrée par ville, profil séparé de l'historique, réponse LLM rejetée si elle ne cite aucun passage `[n]` valide (repli extractif), lieux cités cliquables dans l'Assistant ; repli local hors-ligne avec les mêmes règles d'intention |
| F05 | Recommandation item-based | `GET /places/{id}/similar` : similarité cosinus entre embeddings des lieux ; section « Lieux similaires » de la fiche |
| F06 | Suggestions de démarrage à froid | « Suggestions pour vous » sur l'Accueil, scorées depuis les préférences (catégorie, tags, budget, note) ; `POST /cold-start` côté backend |
| F07 | Favoris | Cœur sur cartes/listes/fiche, liste des favoris, filtre par ville, retrait |
| F08 | Avis et notes | Lire/publier sur la fiche (note 1-5 étoiles + commentaire) ; les avis masqués par un administrateur disparaissent de la lecture publique |
| F09 | Administration | Interface Flutter dédiée (diagramme `docs/diag-admin.jpeg`) : gérer les lieux, les documents/passages RAG et modérer les avis — accessible uniquement aux comptes `app_metadata.role = admin`, via l'API backend protégée (`/admin/...`) + RLS Supabase ; voir « Administration (F09) » |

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

Endpoints publics : `GET /health`, `GET /places`, `GET /places/{id}/similar`,
`POST /chat`, `POST /cold-start`.

Endpoints d'administration (jeton Supabase `Authorization: Bearer <access_token>`
d'un compte `app_metadata.role = admin` exigé) : `GET /admin/me` ;
`GET|POST /admin/places`, `PUT|DELETE /admin/places/{place_id}` ;
`GET /admin/chunks?place_id=&lang=`, `POST /admin/chunks`,
`PUT|DELETE /admin/chunks/{chunk_id}` ; `GET /admin/reviews`,
`PATCH /admin/reviews/{id}` (`{"status": "visible" | "hidden"}`),
`DELETE /admin/reviews/{id}`. Codes d'erreur : 401 (jeton absent/expiré),
403 (non-admin), 404, 409 (conflit), 422 (validation), 503 (Supabase non
configuré côté backend).

Tests : `pip install -r requirements-dev.txt && pytest -q` (49 tests :
conversation, admin, migration, API, RAG). Le test RLS réel nécessite Docker :
`python supabase/tests/admin_rls_test.py` (38 vérifications, conteneur
PostgreSQL jetable, voir « Vérification de la migration et de la RLS »).

### 2. Application Flutter

```powershell
cd mobile
flutter pub get
```

L'app est **toujours connectée à Supabase** : aucun mode démo local n'existe.
Pour des raisons de sécurité, **aucune URL de projet ni clé n'est stockée dans
ce dépôt**. Fournissez-les à chaque lancement/compilation via `--dart-define`
(ou un script local ignoré par Git, par exemple `mobile/.run_local.ps1`) :

```powershell
flutter run `
  --dart-define=SUPABASE_URL=https://<ref>.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=<clé publique> `
  --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

Seule une **clé publique** (`sb_publishable_...` ou clé `anon` legacy,
protégée par les policies RLS) est acceptée par l'application : `AppConfig`
refuse explicitement une clé `service_role` (`sb_secret_...`) ou un Personal
Access Token (`sbp_...`). Ces secrets restent exclusivement côté backend /
outils d'administration, dans `backend/.env` (ignoré par Git).

La session Supabase est persistée et renouvelée automatiquement au redémarrage
et au retour de l'application ; en cas de coupure réseau, l'application réessaie
puis propose « Réessayer » sans jamais basculer en mode démo local. Sans
`--dart-define`, un écran explicite indique la configuration manquante.

Sur **émulateur Android**, `127.0.0.1` désigne l'émulateur lui-même :
utiliser `--dart-define=API_BASE_URL=http://10.0.2.2:8000`. Sur un appareil
physique, indiquer l'adresse LAN de la machine qui héberge le backend.

### 3. Supabase (S2/S3 du planning)

1. Créer le projet sur supabase.com.
2. SQL Editor → exécuter `supabase/schema.sql` (tables, pgvector, RLS,
   policies et permissions Data API).
3. SQL Editor → exécuter `supabase/migrations/20261223_admin.sql` (rôle
   administrateur, politiques RLS d'écriture admin, colonnes et trigger de
   modération des avis). Le script est idempotent et **ne supprime aucune
   donnée** : il ajoute des colonnes avec valeur par défaut (`moderation_status
   = 'visible'`, `moderated_by`, `moderated_at`), remplace uniquement les
   politiques concernées et recharge le cache PostgREST. Il peut être exécuté
   avant ou après l'étape 4/5.
4. Charger les 55 lieux avec `supabase/seed_places.sql` dans le SQL Editor.
   Le script utilise `on conflict (id) do update` et peut être relancé.
5. Copier `backend/.env.example` vers `backend/.env`, puis renseigner
   `SUPABASE_URL` et `SUPABASE_SERVICE_ROLE_KEY` avec l’URL du projet et une
   clé secrète Supabase. Le backend et l’ingestion chargent ce fichier; il est
   ignoré par Git. Depuis `backend/`, lancer `python scripts/ingest.py`
   (`python scripts/ingest.py --dry-run` génère les chunks sans écrire).
   La clé secrète reste réservée au backend et ne doit jamais être passée à
   Flutter.
6. Créer le compte administrateur : voir « Administration (F09) — compte
   administrateur ».

L'application charge le catalogue Supabase (avec repli sur les assets si la
table est vide ou momentanément indisponible) et synchronise profils, favoris
et avis sous les policies RLS. La connexion Supabase est conservée entre les
redémarrages : Supabase persiste le jeton de session et le renouvelle
automatiquement (`persistSession`, `autoRefreshToken`).

La dimension du schéma (`vector(384)`) correspond au provider local et aux
modèles type multilingual-MiniLM. Si un modèle d'embeddings distant
(ex. 1536 dimensions) est activé, adapter la dimension dans le schéma.

## Administration (F09)

Le diagramme `docs/diag-admin.jpeg` (acteur « Administrateur » → gérer les
lieux, gérer le document source, modérer les avis, avec `«include»`
S'inscrire / Se connecter) est implémenté par une interface Flutter dédiée,
accessible depuis **Profil → Espace administrateur** uniquement pour un compte
administrateur.

### Ce que permet l'interface

- **Lieux** : liste des lieux Supabase, création, modification (tous les champs
  du document-source : noms FR/EN, ville, catégorie, descriptions, horaires,
  tarifs, niveau de prix, adresse, note, coordonnées, tags, photo et crédit) et
  suppression avec confirmation. La mise à jour d'un lieu régénère ses passages
  RAG générés et met à jour l'index en mémoire du backend ; les passages
  personnalisés créés depuis l'administration sont conservés.
- **Documents RAG** : liste des passages (`document_chunks`) filtrable par lieu
  et par langue, création (lieu, langue `fr`/`en`, contenu ≥ 10 caractères),
  édition du contenu, suppression avec confirmation.
- **Avis** : liste de tous les avis (auteur, lieu, note, commentaire, statut),
  filtre Tous / Visibles / Masqués, masquage et rétablissement (confirmation,
  traçabilité `moderated_by`/`moderated_at` côté serveur), suppression.
- Chaque écran gère les états **chargement**, **vide**, **erreur** (message
  localisé + « Réessayer ») et les actions en cours ; aucune donnée n'est
  inventée : tout provient de l'API backend / Supabase. En **mode démo local**
  (sans Supabase), l'entrée n'apparaît pas et un accès direct à l'écran est
  refusé sans appel réseau.

### Modèle de sécurité (défense en profondeur)

1. **Rôle de confiance serveur** : `app_metadata.role = "admin"` est la seule
   source du rôle. `user_metadata` (modifiable par le client) n'est jamais lu,
   ni par Flutter, ni par le backend, ni par les fonctions SQL.
2. **Flutter** : l'entrée du Profil et l'écran d'administration lisent
   `app_metadata` pour la navigation ; un compte sans rôle valide voit un
   message « Accès refusé ». Aucune clé `service_role`, aucun mot de passe ni
   e-mail d'administrateur n'est présent dans le code ou les assets Flutter.
3. **Backend** : chaque route `/admin/...` vérifie le jeton Supabase auprès de
   `GET /auth/v1/user`, exige `app_metadata.role == "admin"` (401 si jeton
   absent/expiré, 403 si rôle insuffisant, sans toucher à la base), puis agit
   avec la clé `service_role` lue dans `backend/.env` (jamais exposée).
4. **Base de données** : la migration ajoute `public.is_admin()` (fonction
   `security definer`, `search_path` fixé, lit `auth.jwt() -> 'app_metadata'`)
   et des politiques RLS explicites : écriture des lieux et passages réservée
   à `is_admin()`, lecture publique conservée ; les avis masqués ne sont plus
   lisibles que par leur auteur et les administrateurs ; un trigger empêche un
   utilisateur ordinaire de modifier `moderation_status`, `moderated_by` ou
   `moderated_at` sur ses propres avis.
5. **Sessions** : un 401 de l'API d'administration tente un renouvellement de
   session une seule fois ; s'il échoue, la session est fermée proprement et
   l'écran de connexion affiche « Votre session a expiré. Reconnectez-vous
   pour continuer. ».

### Compte administrateur (identifiants définis par vous)

Aucun identifiant n'est fourni dans le dépôt : vous choisissez vous-même
l'e-mail et le mot de passe, hors du code et sans les communiquer dans un
chat. Prérequis : `backend/.env` contient `SUPABASE_URL` et
`SUPABASE_SERVICE_ROLE_KEY` (clé secrète du projet, jamais dans Flutter), et
la migration `supabase/migrations/20261223_admin.sql` est appliquée.

1. Définir `ADMIN_EMAIL` et `ADMIN_PASSWORD` (8 caractères minimum) dans votre
   shell **ou** dans `backend/.env` (fichier ignoré par Git, jamais commité) :

   ```dotenv
   ADMIN_EMAIL=votre-email@exemple.tld
   ADMIN_PASSWORD=...   # votre mot de passe, à vous seul
   # ADMIN_UPDATE_PASSWORD=1   # option : réinitialiser le mot de passe d'un compte existant
   ```

   En PowerShell (session courante uniquement, rien n'est écrit sur disque) :

   ```powershell
   $env:ADMIN_EMAIL = "votre-email@exemple.tld"
   $env:ADMIN_PASSWORD = "<votre mot de passe>"
   ```

   Le mot de passe doit être saisi par vous à cet endroit ; ne le collez ni
   dans le dépôt, ni dans `.env.example`, ni dans une conversation.

2. Depuis `backend/` (environnement virtuel activé) :

   ```powershell
   python scripts/bootstrap_admin.py --dry-run   # vérifie la configuration, n'écrit rien
   python scripts/bootstrap_admin.py             # crée le compte ou promeut le compte existant
   ```

   Le script utilise l'API Admin de Supabase Auth avec la clé `service_role`
   (côté serveur uniquement) : compte inexistant → création avec e-mail déjà
   confirmé et `app_metadata: {"role": "admin"}` ; compte existant → fusion de
   `app_metadata` pour ajouter `role = "admin"` sans modifier le mot de passe
   (sauf `ADMIN_UPDATE_PASSWORD=1`). Il n'affiche jamais l'e-mail, le mot de
   passe ni la clé ; les messages d'erreur ne contiennent que le code HTTP et
   un descriptif générique.

3. Lancer Flutter avec `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY` et
   `API_BASE_URL` (voir ci-dessus), puis se connecter avec ce compte. Si une
   session était déjà ouverte avant la promotion, se déconnecter puis se
   reconnecter pour obtenir un jeton portant `app_metadata.role = "admin"`.
   L'entrée **Profil → Espace administrateur** apparaît alors.

Pour retirer le rôle : dans le tableau de bord Supabase (Authentication →
Users → `app_metadata`), supprimer `role` ou le passer à une autre valeur ;
le backend refusera immédiatement les actions avec 403.

### Vérification de la migration et de la RLS

Les politiques RLS et la migration sont testées pour de vrai dans un conteneur
PostgreSQL 16 jetable avec un schéma `auth` simulé (Docker requis, aucun accès
à un projet Supabase réel) :

```powershell
python supabase/tests/admin_rls_test.py
```

Le script (`supabase/tests/00_auth_stub.sql` + `admin_rls_test.py`) vérifie
l'application de la migration deux fois (idempotence), la conservation des
données existantes, `is_admin()` sur `app_metadata` seul (`user_metadata.role
= admin` ignoré), le refus des écritures lieux/passages/avis pour un
utilisateur ordinaire, l'autorisation pour l'admin et `service_role`, la
neutralisation par trigger d'une auto-modification du statut de modération, et
le filtrage de lecture des avis masqués (anon, autre utilisateur, auteur,
admin) — 38 vérifications. `backend/tests/test_migration.py` complète ces
essais par des contrôles statiques toujours exécutables (rôle, politiques,
trigger, absence de secret serveur dans Flutter, sécurité du script
d'amorçage).

**Limite** : l'intégration à un projet Supabase réellement provisionné (login
GoTrue réel, cache de schéma PostgREST, appels `service_role` HTTP, pgvector)
n'a pas pu être exécutée dans cet environnement ; elle dépend de la création
de votre projet et de l'application des scripts ci-dessus. Le test Docker
valide le SQL et les politiques avec un stub `auth`, pas la configuration
Supabase elle-même.

## Données

`data/places.json` est le document-source structuré (S1) : **55 lieux**
répartis sur les 6 villes (Casablanca 9, Marrakech 10, Tanger 9, Fès 9,
Rabat 9, Agadir 9), avec description FR/EN, horaires, tarif, adresse, note,
tags, coordonnées approximatives et photo. L'app embarque une copie dans
`mobile/assets/places.json` — **resynchroniser les deux fichiers après
toute modification** des données. Les horaires/tarifs sont indicatifs pour
la démonstration et doivent être validés par l'administrateur (F09).

Chaque lieu a **sa propre photo réelle**, libre de droits (Wikimedia
Commons, licence indiquée lieu par lieu dans `image_credit`) : copie JPEG
embarquée dans `mobile/assets/images/places/<id>.jpg` (affichage hors-ligne
dans cartes, listes, fiche et hero d'accueil) et `image_url` distante
exposée par l'API / stockable dans la colonne `places.image_url` de
Supabase. Régénération : `python backend/scripts/fetch_place_photos.py`
(pip install pillow, internet requis ; correspondance sauvegardée dans
`PLACE_FILES`). Le dégradé aux couleurs de la ville reste le repli si une
photo est indisponible.

## État de vérification (environnement de développement)

- `flutter analyze` : aucun problème.
- `flutter test` : 41 tests verts — moteur conversationnel et repli local
  (salutations sans lieux, « je m'appelle Rayane » puis rappel du prénom sans
  invention, suivi touristique avec ville, hors périmètre sans sources,
  langue FR/EN, historique borné), recommandations, parsing, écrans
  Connexion/Inscription, service et état d'administration, garde d'accès
  (mode démo, compte ordinaire, 403 backend, session expirée, entrée Profil
  masquée/affichée), rendu mobile 390×844 et large 1024×768.
- `flutter build web --release` : réussi.
- Backend : `pytest -q` → 49 tests verts (conversation, admin, migration,
  API, RAG) ; les tests n'effectuent aucun appel réseau réel (variables
  LLM/Supabase neutralisées par `tests/conftest.py`).
- Migration + RLS : `python supabase/tests/admin_rls_test.py` → 38/38
  vérifications dans un PostgreSQL 16 jetable (Docker), avec stub `auth`.
- **Non exécuté ici** : intégration à un projet Supabase réel (GoTrue,
  PostgREST, pgvector, clé `service_role` HTTP) et `flutter build apk`
  (Android SDK absent) ; la vérification Flutter s'est faite via
  analyze/tests/build web.

## Planning (suivi §6)

- S1 Conception/données : fait (ce dépôt, cahier des charges, maquette, schéma).
- S2 Supabase + Flutter (auth, préférences, consultation) : fait en mode
  démo local + code Supabase prêt à activer avec vos identifiants.
- S3 FastAPI RAG (découpage, embeddings, pgvector) : fait en mode local ;
  indexation pgvector via `ingest.py` dès le projet Supabase créé.
- S4 Personnalisation + item-based + intégration Flutter : fait.
- S5 Favoris, avis, administration, démarrage à froid : fait — interface
  d'administration Flutter (lieux, passages RAG, avis), backend protégé,
  migration SQL et RLS validées sur PostgreSQL jetable.
- S6 Évaluation, tests, rapport, démonstration : tests automatisés fournis ;
  rapport et soutenance restent à produire.
