import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';

/// Traductions FR/EN de l'interface (exigence §5 du cahier des charges).
/// `context.tr('cle')` renvoie la chaîne dans la langue courante du profil.
const Map<String, Map<String, String>> _strings = {
  // Navigation / écrans principaux
  'app_title': {'fr': 'Morocco Smart Travel', 'en': 'Morocco Smart Travel'},
  'nav_home': {'fr': 'Accueil', 'en': 'Home'},
  'nav_explore': {'fr': 'Explorer', 'en': 'Explore'},
  'nav_assistant': {'fr': 'Assistant', 'en': 'Assistant'},
  'nav_favorites': {'fr': 'Favoris', 'en': 'Favorites'},
  'nav_profile': {'fr': 'Profil', 'en': 'Profile'},

  // Connexion / inscription (maquette)
  'login_title': {'fr': 'Connexion', 'en': 'Log in'},
  'login_subtitle': {
    'fr': 'Bienvenue dans votre guide touristique du Maroc',
    'en': 'Welcome to your Morocco travel guide'
  },
  'email_label': {'fr': 'Adresse e-mail', 'en': 'Email address'},
  'email_hint': {'fr': 'vous@exemple.com', 'en': 'you@example.com'},
  'password_label': {'fr': 'Mot de passe', 'en': 'Password'},
  'password_hint': {'fr': 'Votre mot de passe', 'en': 'Your password'},
  'password_confirm_label': {
    'fr': 'Confirmer le mot de passe',
    'en': 'Confirm password'
  },
  'login_button': {'fr': 'Se connecter', 'en': 'Log in'},
  'register_button_title': {'fr': 'Créer le compte', 'en': 'Create account'},
  'register_link': {
    'fr': 'Créer un compte',
    'en': 'Create an account'
  },
  'already_registered': {
    'fr': 'Déjà inscrit ? Se connecter',
    'en': 'Already registered? Log in'
  },
  'register_title': {'fr': 'Inscription', 'en': 'Sign up'},
  'register_subtitle': {
    'fr': 'Créez votre compte pour personnaliser votre voyage',
    'en': 'Create your account to personalise your trip'
  },
  'consent_text': {
    'fr': 'J\'accepte que mes données (profil et préférences) soient '
        'conservées pour personnaliser mes recommandations, conformément '
        'à la loi 09-08 relative à la protection des données personnelles.',
    'en': 'I agree to my data (profile and preferences) being kept to '
        'personalise my recommendations, in accordance with law 09-08 on '
        'personal data protection.'
  },
  'consent_required': {
    'fr': 'Le consentement est requis pour créer un compte.',
    'en': 'Consent is required to create an account.'
  },
  'demo_mode_banner': {
    'fr': 'Mode démo local : aucun projet Supabase configuré. '
        'Les données sont conservées sur cet appareil.',
    'en': 'Local demo mode: no Supabase project configured. '
        'Data is stored on this device.'
  },
  'supabase_mode_banner': {
    'fr': 'Connecté via Supabase Auth.',
    'en': 'Signed in via Supabase Auth.'
  },

  // Préférences initiales (maquette)
  'preferences_title': {'fr': 'Préférences initiales', 'en': 'Your preferences'},
  'preferences_subtitle': {
    'fr': 'Ces informations personnalisent vos suggestions et l\'assistant.',
    'en': 'This information personalises your suggestions and the assistant.'
  },
  'interests_title': {
    'fr': 'Centres d\'intérêt (choix multiples)',
    'en': 'Interests (multiple choice)'
  },
  'interests_hint': {
    'fr': 'Sélectionnez au moins un centre d\'intérêt.',
    'en': 'Select at least one interest.'
  },
  'budget_title': {'fr': 'Budget', 'en': 'Budget'},
  'duration_title': {
    'fr': 'Durée du séjour et rythme',
    'en': 'Stay duration and rhythm'
  },
  'duration_label': {'fr': 'Durée du séjour', 'en': 'Stay duration'},
  'rhythm_label': {'fr': 'Rythme', 'en': 'Rhythm'},
  'continue_button': {'fr': 'Continuer', 'en': 'Continue'},
  'save_button': {'fr': 'Enregistrer', 'en': 'Save'},

  // Accueil (maquette)
  'home_suggestions': {
    'fr': 'Suggestions pour vous',
    'en': 'Suggested for you'
  },
  'home_popular': {'fr': 'Lieux populaires', 'en': 'Popular places'},
  'home_choose_city': {'fr': 'Ville', 'en': 'City'},
  'home_greeting': {'fr': 'Bonjour', 'en': 'Hello'},
  'home_coldstart_subtitle': {
    'fr': 'D\'après vos préférences (démarrage à froid)',
    'en': 'Based on your preferences (cold start)'
  },
  'see_all': {'fr': 'Tout voir', 'en': 'See all'},
  'backend_online': {'fr': 'Assistant RAG connecté', 'en': 'RAG assistant online'},
  'backend_offline': {
    'fr': 'Assistant local (backend FastAPI injoignable)',
    'en': 'Local assistant (FastAPI backend unreachable)'
  },

  // Explorer (maquette)
  'explore_title': {'fr': 'Explorer', 'en': 'Explore'},
  'explore_search_hint': {
    'fr': 'Rechercher un lieu, un mot-clé…',
    'en': 'Search a place, a keyword…'
  },
  'filter_all_categories': {'fr': 'Toutes', 'en': 'All'},
  'filter_price_all': {'fr': 'Tous tarifs', 'en': 'Any price'},
  'filter_free': {'fr': 'Gratuit', 'en': 'Free'},
  'filter_affordable': {'fr': 'Abordable', 'en': 'Affordable'},
  'explore_empty': {
    'fr': 'Aucun lieu ne correspond à ces critères.',
    'en': 'No place matches these criteria.'
  },
  'clear_filters': {'fr': 'Réinitialiser les filtres', 'en': 'Reset filters'},

  // Assistant (maquette)
  'assistant_title': {'fr': 'Assistant', 'en': 'Assistant'},
  'assistant_subtitle': {
    'fr': 'Posez vos questions touristiques : les réponses s\'appuient sur '
        'la base documentaire et citent leurs sources.',
    'en': 'Ask your travel questions: answers are grounded in the document '
        'base and cite their sources.'
  },
  'assistant_input_hint': {
    'fr': 'Écrivez votre question…',
    'en': 'Type your question…'
  },
  'assistant_context_city': {'fr': 'Ville (optionnel)', 'en': 'City (optional)'},
  'assistant_all_cities': {'fr': 'Toutes', 'en': 'All'},
  'assistant_clear_history': {
    'fr': 'Effacer l\'historique',
    'en': 'Clear history'
  },
  'assistant_thinking': {'fr': 'Recherche dans la base…', 'en': 'Searching the base…'},
  'assistant_empty_history': {
    'fr': 'Aucune conversation pour le moment. Posez une première question !',
    'en': 'No conversation yet. Ask your first question!'
  },
  'assistant_local_fallback_note': {
    'fr': 'Réponse locale (backend indisponible) construite à partir des lieux du guide.',
    'en': 'Local answer (backend unavailable) built from the guide places.'
  },
  'suggestion_q1': {
    'fr': 'Que visiter dans la médina de Fès ?',
    'en': 'What to visit in the medina of Fès?'
  },
  'suggestion_q2': {
    'fr': 'Quels jardins visiter à Marrakech ?',
    'en': 'Which gardens to visit in Marrakech?'
  },
  'suggestion_q3': {
    'fr': 'Une plage tranquille à Agadir ?',
    'en': 'A quiet beach in Agadir?'
  },

  // Fiche du lieu (maquette)
  'place_description': {'fr': 'Description', 'en': 'Description'},
  'place_hours': {'fr': 'Horaires', 'en': 'Opening hours'},
  'place_price': {'fr': 'Tarif', 'en': 'Price'},
  'place_address': {'fr': 'Adresse', 'en': 'Address'},
  'add_to_favorites': {'fr': 'Ajouter aux favoris', 'en': 'Add to favorites'},
  'remove_from_favorites': {
    'fr': 'Retirer des favoris',
    'en': 'Remove from favorites'
  },
  'reviews_title': {'fr': 'Avis', 'en': 'Reviews'},
  'reviews_empty': {
    'fr': 'Aucun avis pour le moment. Soyez le premier à partager votre expérience.',
    'en': 'No reviews yet. Be the first to share your experience.'
  },
  'review_your_rating': {'fr': 'Votre note', 'en': 'Your rating'},
  'review_comment_hint': {
    'fr': 'Partagez votre expérience…',
    'en': 'Share your experience…'
  },
  'review_publish': {'fr': 'Publier l\'avis', 'en': 'Publish review'},
  'similar_places': {'fr': 'Lieux similaires', 'en': 'Similar places'},
  'similar_subtitle': {
    'fr': 'Recommandation item-based (similarité cosinus)',
    'en': 'Item-based recommendation (cosine similarity)'
  },
  'reviews_count_label': {'fr': 'avis', 'en': 'reviews'},

  // Favoris (maquette)
  'favorites_title': {'fr': 'Favoris', 'en': 'Favorites'},
  'favorites_empty_title': {
    'fr': 'Aucun lieu en favoris',
    'en': 'No favorite places yet'
  },
  'favorites_empty_subtitle': {
    'fr': 'Touchez le cœur d\'un lieu pour le retrouver ici.',
    'en': 'Tap the heart on a place to find it here.'
  },
  'favorites_discover': {'fr': 'Découvrir des lieux', 'en': 'Discover places'},
  'favorites_filter_city': {'fr': 'Filtrer par ville', 'en': 'Filter by city'},
  'favorites_all_cities': {'fr': 'Toutes', 'en': 'All'},
  'remove_favorite': {'fr': 'Retirer un favori', 'en': 'Remove a favorite'},

  // Profil (maquette)
  'profile_title': {'fr': 'Profil', 'en': 'Profile'},
  'profile_edit_preferences': {
    'fr': 'Modifier les préférences',
    'en': 'Edit preferences'
  },
  'profile_language': {'fr': 'Choisir la langue', 'en': 'Choose language'},
  'profile_logout': {'fr': 'Se déconnecter', 'en': 'Log out'},
  'logout_confirm_title': {'fr': 'Se déconnecter ?', 'en': 'Log out?'},
  'logout_confirm_body': {
    'fr': 'Vous devrez vous reconnecter pour retrouver vos données.',
    'en': 'You will need to log in again to access your data.'
  },
  'cancel': {'fr': 'Annuler', 'en': 'Cancel'},
  'confirm': {'fr': 'Confirmer', 'en': 'Confirm'},
  'profile_data_note': {
    'fr': 'Données personnelles traitées selon la loi 09-08, avec votre '
        'consentement, pour la seule personnalisation du guide.',
    'en': 'Personal data processed under law 09-08, with your consent, '
        'solely to personalise the guide.'
  },
  'profile_api_label': {'fr': 'Backend FastAPI', 'en': 'FastAPI backend'},

  // Divers
  'error_generic': {
    'fr': 'Une erreur est survenue. Réessayez.',
    'en': 'Something went wrong. Please retry.'
  },
  'error_invalid_email': {
    'fr': 'Adresse e-mail invalide.',
    'en': 'Invalid email address.'
  },
  'error_password_short': {
    'fr': 'Mot de passe trop court (6 caractères minimum).',
    'en': 'Password too short (6 characters minimum).'
  },
  'error_password_mismatch': {
    'fr': 'Les mots de passe ne correspondent pas.',
    'en': 'Passwords do not match.'
  },
  'error_account_exists': {
    'fr': 'Un compte existe déjà avec cet e-mail (mode démo local).',
    'en': 'An account already exists with this email (local demo mode).'
  },
  'error_wrong_credentials': {
    'fr': 'E-mail ou mot de passe incorrect.',
    'en': 'Incorrect email or password.'
  },
  'error_no_account': {
    'fr': 'Aucun compte démo pour cet e-mail. Créez un compte.',
    'en': 'No demo account for this email. Please sign up.'
  },
  'saved_snackbar': {'fr': 'Préférences enregistrées.', 'en': 'Preferences saved.'},
  'review_published_snackbar': {
    'fr': 'Merci ! Votre avis a été publié.',
    'en': 'Thank you! Your review was published.'
  },
  'loading': {'fr': 'Chargement…', 'en': 'Loading…'},
  'app_tagline': {
    'fr': 'Casablanca · Marrakech · Tanger · Fès · Rabat · Agadir',
    'en': 'Casablanca · Marrakech · Tangier · Fès · Rabat · Agadir'
  },
};

extension AppLocalizationsX on BuildContext {
  bool get isEn =>
      watch<AppState>().preferences.language == 'en';

  String tr(String key) {
    final lang = watch<AppState>().preferences.language;
    final entry = _strings[key];
    if (entry == null) return key;
    return entry[lang] ?? entry['fr'] ?? key;
  }

  /// Variante sans écoute (pour les callbacks).
  String trPeek(String key) {
    final lang = read<AppState>().preferences.language;
    final entry = _strings[key];
    if (entry == null) return key;
    return entry[lang] ?? entry['fr'] ?? key;
  }
}
