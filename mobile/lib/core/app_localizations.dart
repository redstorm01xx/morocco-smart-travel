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
    'en': 'Welcome to your Morocco travel guide',
  },
  'email_label': {'fr': 'Adresse e-mail', 'en': 'Email address'},
  'email_hint': {'fr': 'vous@exemple.com', 'en': 'you@example.com'},
  'password_label': {'fr': 'Mot de passe', 'en': 'Password'},
  'password_hint': {'fr': 'Votre mot de passe', 'en': 'Your password'},
  'password_confirm_label': {
    'fr': 'Confirmer le mot de passe',
    'en': 'Confirm password',
  },
  'login_button': {'fr': 'Se connecter', 'en': 'Log in'},
  'register_button_title': {'fr': 'Créer le compte', 'en': 'Create account'},
  'register_link': {'fr': 'Créer un compte', 'en': 'Create an account'},
  'already_registered': {
    'fr': 'Déjà inscrit ? Se connecter',
    'en': 'Already registered? Log in',
  },
  'register_title': {'fr': 'Inscription', 'en': 'Sign up'},
  'register_subtitle': {
    'fr': 'Créez votre compte pour personnaliser votre voyage',
    'en': 'Create your account to personalise your trip',
  },
  'consent_text': {
    'fr':
        'J\'accepte que mes données (profil et préférences) soient '
        'conservées pour personnaliser mes recommandations, conformément '
        'à la loi 09-08 relative à la protection des données personnelles.',
    'en':
        'I agree to my data (profile and preferences) being kept to '
        'personalise my recommendations, in accordance with law 09-08 on '
        'personal data protection.',
  },
  'consent_required': {
    'fr': 'Le consentement est requis pour créer un compte.',
    'en': 'Consent is required to create an account.',
  },
  'demo_mode_banner': {
    'fr':
        'Mode démo local : aucun projet Supabase configuré. '
        'Les données sont conservées sur cet appareil.',
    'en':
        'Local demo mode: no Supabase project configured. '
        'Data is stored on this device.',
  },
  'supabase_mode_banner': {
    'fr': 'Connecté via Supabase Auth.',
    'en': 'Signed in via Supabase Auth.',
  },

  // Préférences initiales (maquette)
  'preferences_title': {
    'fr': 'Préférences initiales',
    'en': 'Your preferences',
  },
  'preferences_subtitle': {
    'fr': 'Ces informations personnalisent vos suggestions et l\'assistant.',
    'en': 'This information personalises your suggestions and the assistant.',
  },
  'interests_title': {
    'fr': 'Centres d\'intérêt (choix multiples)',
    'en': 'Interests (multiple choice)',
  },
  'interests_hint': {
    'fr': 'Sélectionnez au moins un centre d\'intérêt.',
    'en': 'Select at least one interest.',
  },
  'budget_title': {'fr': 'Budget', 'en': 'Budget'},
  'duration_title': {
    'fr': 'Durée du séjour et rythme',
    'en': 'Stay duration and rhythm',
  },
  'duration_label': {'fr': 'Durée du séjour', 'en': 'Stay duration'},
  'rhythm_label': {'fr': 'Rythme', 'en': 'Rhythm'},
  'continue_button': {'fr': 'Continuer', 'en': 'Continue'},
  'save_button': {'fr': 'Enregistrer', 'en': 'Save'},

  // Accueil (maquette)
  'home_suggestions': {
    'fr': 'Suggestions pour vous',
    'en': 'Suggested for you',
  },
  'home_popular': {'fr': 'Lieux populaires', 'en': 'Popular places'},
  'home_choose_city': {'fr': 'Ville', 'en': 'City'},
  'home_greeting': {'fr': 'Bonjour', 'en': 'Hello'},
  'home_coldstart_subtitle': {
    'fr': 'Des idées à découvrir selon vos envies',
    'en': 'Places to discover based on your interests',
  },
  'home_city_count_one': {
    'fr': '{n} lieu à découvrir',
    'en': '{n} place to discover',
  },
  'home_city_count_many': {
    'fr': '{n} lieux à découvrir',
    'en': '{n} places to discover',
  },
  'see_all': {'fr': 'Tout voir', 'en': 'See all'},
  'backend_online': {'fr': 'Assistant disponible', 'en': 'Assistant available'},
  'backend_offline': {
    'fr': 'Réponses locales disponibles',
    'en': 'Local answers available',
  },

  // Explorer (maquette)
  'explore_title': {'fr': 'Explorer', 'en': 'Explore'},
  'explore_search_hint': {
    'fr': 'Rechercher un lieu, un mot-clé…',
    'en': 'Search a place, a keyword…',
  },
  'filter_all_categories': {'fr': 'Toutes', 'en': 'All'},
  'filter_all_cities': {'fr': 'Toutes', 'en': 'All'},
  'filter_category': {'fr': 'Catégorie', 'en': 'Category'},
  'filter_price_all': {'fr': 'Tous tarifs', 'en': 'Any price'},
  'filter_free': {'fr': 'Gratuit', 'en': 'Free'},
  'filter_affordable': {'fr': 'Abordable', 'en': 'Affordable'},
  'explore_empty': {
    'fr': 'Aucun lieu ne correspond à ces critères.',
    'en': 'No place matches these criteria.',
  },
  'explore_empty_subtitle': {
    'fr': 'Essayez un autre mot-clé ou élargissez vos filtres.',
    'en': 'Try another keyword or broaden your filters.',
  },
  'explore_results_one': {'fr': '{n} lieu', 'en': '{n} place'},
  'explore_results_many': {'fr': '{n} lieux', 'en': '{n} places'},
  'explore_sort_top_rated': {'fr': 'Mieux notés', 'en': 'Top rated'},
  'clear_filters': {'fr': 'Réinitialiser les filtres', 'en': 'Reset filters'},
  'clear_search': {'fr': 'Effacer la recherche', 'en': 'Clear search'},
  'back_button': {'fr': 'Retour', 'en': 'Back'},

  // Assistant (maquette)
  'assistant_title': {'fr': 'Assistant', 'en': 'Assistant'},
  'assistant_subtitle': {
    'fr':
        'Posez vos questions touristiques : les réponses s\'appuient sur '
        'la base documentaire et citent leurs sources.',
    'en':
        'Ask your travel questions: answers are grounded in the document '
        'base and cite their sources.',
  },
  'assistant_input_hint': {
    'fr': 'Écrivez votre question…',
    'en': 'Type your question…',
  },
  'assistant_context_city': {
    'fr': 'Ville (optionnel)',
    'en': 'City (optional)',
  },
  'assistant_all_cities': {'fr': 'Toutes', 'en': 'All'},
  'assistant_clear_history': {
    'fr': 'Effacer l\'historique',
    'en': 'Clear history',
  },
  'assistant_thinking': {
    'fr': 'Recherche dans la base…',
    'en': 'Searching the base…',
  },
  'assistant_empty_history': {
    'fr': 'Aucune conversation pour le moment. Posez une première question !',
    'en': 'No conversation yet. Ask your first question!',
  },
  'assistant_welcome_title': {
    'fr': 'Comment puis-je vous aider ?',
    'en': 'How can I help you?',
  },
  'send_message': {'fr': 'Envoyer le message', 'en': 'Send message'},
  'assistant_local_fallback_note': {
    'fr': 'Réponse locale (backend indisponible) construite à partir des lieux du guide.',
    'en': 'Local answer (backend unavailable) built from the guide places.',
  },
  'suggestion_q1': {
    'fr': 'Que visiter dans la médina de Fès ?',
    'en': 'What to visit in the medina of Fès?',
  },
  'suggestion_q2': {
    'fr': 'Quels jardins visiter à Marrakech ?',
    'en': 'Which gardens to visit in Marrakech?',
  },
  'suggestion_q3': {
    'fr': 'Une plage tranquille à Agadir ?',
    'en': 'A quiet beach in Agadir?',
  },

  // Fiche du lieu (maquette)
  'place_description': {'fr': 'Description', 'en': 'Description'},
  'place_hours': {'fr': 'Horaires', 'en': 'Opening hours'},
  'place_price': {'fr': 'Tarif', 'en': 'Price'},
  'place_address': {'fr': 'Adresse', 'en': 'Address'},
  'add_to_favorites': {'fr': 'Ajouter aux favoris', 'en': 'Add to favorites'},
  'remove_from_favorites': {
    'fr': 'Retirer des favoris',
    'en': 'Remove from favorites',
  },
  'reviews_title': {'fr': 'Avis', 'en': 'Reviews'},
  'reviews_empty': {
    'fr': 'Aucun avis pour le moment. Soyez le premier à partager votre expérience.',
    'en': 'No reviews yet. Be the first to share your experience.',
  },
  'review_your_rating': {'fr': 'Votre note', 'en': 'Your rating'},
  'review_comment_hint': {
    'fr': 'Partagez votre expérience…',
    'en': 'Share your experience…',
  },
  'review_publish': {'fr': 'Publier l\'avis', 'en': 'Publish review'},
  'similar_places': {'fr': 'Lieux similaires', 'en': 'Similar places'},
  'similar_subtitle': {
    'fr': 'Recommandation item-based (similarité cosinus)',
    'en': 'Item-based recommendation (cosine similarity)',
  },
  'reviews_count_label': {'fr': 'avis', 'en': 'reviews'},
  'photo_credit_prefix': {'fr': 'Photo : ', 'en': 'Photo: '},
  'review_star_tooltip': {'fr': 'Note {n} sur 5', 'en': 'Rate {n} out of 5'},
  'similar_empty': {
    'fr': 'Aucun lieu similaire à afficher pour le moment.',
    'en': 'No similar places to show yet.',
  },
  'place_not_found': {'fr': 'Lieu introuvable', 'en': 'Place not found'},

  // Favoris (maquette)
  'favorites_title': {'fr': 'Favoris', 'en': 'Favorites'},
  'favorites_empty_title': {
    'fr': 'Aucun lieu en favoris',
    'en': 'No favorite places yet',
  },
  'favorites_empty_subtitle': {
    'fr': 'Touchez le cœur d\'un lieu pour le retrouver ici.',
    'en': 'Tap the heart on a place to find it here.',
  },
  'favorites_discover': {'fr': 'Découvrir des lieux', 'en': 'Discover places'},
  'favorites_filter_city': {'fr': 'Filtrer par ville', 'en': 'Filter by city'},
  'favorites_all_cities': {'fr': 'Toutes', 'en': 'All'},
  'favorites_filter_empty_title': {
    'fr': 'Aucun favori dans cette ville',
    'en': 'No favorites in this city',
  },
  'favorites_filter_empty_subtitle': {
    'fr': 'Choisissez une autre ville ou affichez tous vos favoris.',
    'en': 'Choose another city or show all your favorites.',
  },
  'remove_favorite': {'fr': 'Retirer un favori', 'en': 'Remove a favorite'},

  // Profil (maquette)
  'profile_title': {'fr': 'Profil', 'en': 'Profile'},
  'profile_edit_preferences': {
    'fr': 'Modifier les préférences',
    'en': 'Edit preferences',
  },
  'profile_language': {'fr': 'Choisir la langue', 'en': 'Choose language'},
  'profile_logout': {'fr': 'Se déconnecter', 'en': 'Log out'},
  'logout_confirm_title': {'fr': 'Se déconnecter ?', 'en': 'Log out?'},
  'logout_confirm_body': {
    'fr': 'Vous devrez vous reconnecter pour retrouver vos données.',
    'en': 'You will need to log in again to access your data.',
  },
  'cancel': {'fr': 'Annuler', 'en': 'Cancel'},
  'confirm': {'fr': 'Confirmer', 'en': 'Confirm'},
  'profile_data_note': {
    'fr':
        'Données personnelles traitées selon la loi 09-08, avec votre '
        'consentement, pour la seule personnalisation du guide.',
    'en':
        'Personal data processed under law 09-08, with your consent, '
        'solely to personalise the guide.',
  },
  'profile_api_label': {'fr': 'Backend FastAPI', 'en': 'FastAPI backend'},
  'profile_demo_mode': {'fr': 'Mode démo local', 'en': 'Local demo mode'},
  'profile_supabase_mode': {'fr': 'Supabase Auth', 'en': 'Supabase Auth'},
  'profile_preferences_title': {
    'fr': 'Vos préférences de voyage',
    'en': 'Your travel preferences',
  },
  'profile_no_interests': {
    'fr': 'Aucun centre d\'intérêt sélectionné pour le moment.',
    'en': 'No interests selected yet.',
  },

  // Administration (F09)
  'admin_title': {'fr': 'Administration', 'en': 'Administration'},
  'admin_entry_title': {'fr': 'Espace administrateur', 'en': 'Admin area'},
  'admin_entry_subtitle': {
    'fr': 'Gérer les lieux, les documents RAG et modérer les avis.',
    'en': 'Manage places, RAG documents and moderate reviews.',
  },
  'admin_entry_button': {
    'fr': 'Ouvrir l\'administration',
    'en': 'Open administration',
  },
  'admin_tab_places': {'fr': 'Lieux', 'en': 'Places'},
  'admin_tab_chunks': {'fr': 'Documents RAG', 'en': 'RAG documents'},
  'admin_tab_reviews': {'fr': 'Avis', 'en': 'Reviews'},
  'admin_refresh': {'fr': 'Actualiser', 'en': 'Refresh'},
  'admin_loading': {'fr': 'Chargement des données…', 'en': 'Loading data…'},
  'admin_verifying': {
    'fr': 'Vérification des droits d\'accès…',
    'en': 'Checking access rights…',
  },
  'admin_access_denied_title': {'fr': 'Accès refusé', 'en': 'Access denied'},
  'admin_access_denied_body': {
    'fr':
        'Espace réservé aux administrateurs. Ce compte ne possède pas le '
        'rôle administrateur requis.',
    'en':
        'This area is restricted to administrators. This account does not '
        'have the required administrator role.',
  },
  'admin_error_forbidden': {
    'fr': 'Accès refusé : ce compte ne possède pas le rôle administrateur.',
    'en': 'Access denied: this account does not have the administrator role.',
  },
  'admin_error_session': {
    'fr': 'Session expirée ou invalide. Reconnectez-vous pour continuer.',
    'en': 'Session expired or invalid. Please log in again to continue.',
  },
  'admin_error_network': {
    'fr': 'Backend injoignable. Vérifiez votre connexion puis réessayez.',
    'en': 'Backend unreachable. Check your connection and try again.',
  },
  'admin_error_unavailable': {
    'fr':
        'Service d\'administration indisponible. Vérifiez la configuration '
        'Supabase du backend.',
    'en':
        'Admin service unavailable. Check the backend Supabase configuration.',
  },
  'admin_error_not_found': {
    'fr': 'Ressource introuvable (elle a peut-être déjà été supprimée).',
    'en': 'Resource not found (it may already have been deleted).',
  },
  'admin_error_conflict': {
    'fr': 'Conflit : un enregistrement identique existe déjà.',
    'en': 'Conflict: a matching record already exists.',
  },
  'admin_error_validation': {
    'fr': 'Données invalides. Vérifiez les champs saisis.',
    'en': 'Invalid data. Please check the fields.',
  },
  'admin_error_generic': {
    'fr': 'L\'opération a échoué. Réessayez.',
    'en': 'The operation failed. Please retry.',
  },
  'admin_retry': {'fr': 'Réessayer', 'en': 'Retry'},
  'session_expired': {
    'fr': 'Votre session a expiré. Reconnectez-vous pour continuer.',
    'en': 'Your session has expired. Please log in again to continue.',
  },
  'admin_saved_place': {'fr': 'Lieu enregistré.', 'en': 'Place saved.'},
  'admin_deleted_place': {'fr': 'Lieu supprimé.', 'en': 'Place deleted.'},
  'admin_saved_chunk': {'fr': 'Passage enregistré.', 'en': 'Passage saved.'},
  'admin_deleted_chunk': {'fr': 'Passage supprimé.', 'en': 'Passage deleted.'},
  'admin_review_hidden': {'fr': 'Avis masqué.', 'en': 'Review hidden.'},
  'admin_review_visible': {'fr': 'Avis rétabli.', 'en': 'Review restored.'},
  'admin_review_deleted': {'fr': 'Avis supprimé.', 'en': 'Review deleted.'},
  'admin_delete': {'fr': 'Supprimer', 'en': 'Delete'},
  'admin_edit': {'fr': 'Modifier', 'en': 'Edit'},
  'admin_hide': {'fr': 'Masquer', 'en': 'Hide'},
  'admin_restore': {'fr': 'Rétablir', 'en': 'Restore'},
  'admin_confirm_delete_title': {'fr': 'Supprimer ?', 'en': 'Delete?'},
  'admin_confirm_delete_place_body': {
    'fr':
        'Supprimer définitivement « {name} » ? Ses passages RAG et ses avis '
        'seront aussi supprimés.',
    'en':
        'Permanently delete "{name}"? Its RAG passages and reviews will '
        'also be deleted.',
  },
  'admin_confirm_delete_chunk_body': {
    'fr': 'Supprimer définitivement ce passage de la base documentaire ?',
    'en': 'Permanently delete this passage from the document base?',
  },
  'admin_confirm_delete_review_body': {
    'fr': 'Supprimer définitivement cet avis ?',
    'en': 'Permanently delete this review?',
  },
  'admin_confirm_hide_title': {
    'fr': 'Masquer cet avis ?',
    'en': 'Hide this review?',
  },
  'admin_confirm_hide_review_body': {
    'fr':
        'Masquer cet avis des visiteurs ? Vous pourrez le rétablir plus tard.',
    'en': 'Hide this review from visitors? You can restore it later.',
  },
  'admin_places_count_one': {'fr': '{n} lieu', 'en': '{n} place'},
  'admin_places_count_many': {'fr': '{n} lieux', 'en': '{n} places'},
  'admin_chunks_count_one': {'fr': '{n} passage', 'en': '{n} passage'},
  'admin_chunks_count_many': {'fr': '{n} passages', 'en': '{n} passages'},
  'admin_reviews_count_one': {'fr': '{n} avis', 'en': '{n} review'},
  'admin_reviews_count_many': {'fr': '{n} avis', 'en': '{n} reviews'},
  'admin_places_empty_title': {
    'fr': 'Aucun lieu dans la base Supabase',
    'en': 'No places in the Supabase database',
  },
  'admin_places_empty_body': {
    'fr': 'Ajoutez un premier lieu ou exécutez supabase/seed_places.sql.',
    'en': 'Add a first place or run supabase/seed_places.sql.',
  },
  'admin_add_place': {'fr': 'Ajouter un lieu', 'en': 'Add a place'},
  'admin_new_place': {'fr': 'Nouveau lieu', 'en': 'New place'},
  'admin_edit_place': {'fr': 'Modifier le lieu', 'en': 'Edit place'},
  'admin_field_id': {
    'fr': 'Identifiant (optionnel)',
    'en': 'Identifier (optional)',
  },
  'admin_field_id_hint': {
    'fr': 'ex. jardin-majorelle (généré depuis le nom si vide)',
    'en': 'e.g. jardin-majorelle (generated from name if empty)',
  },
  'admin_invalid_id': {
    'fr': 'Identifiant invalide : minuscules, chiffres et tirets uniquement.',
    'en': 'Invalid identifier: lowercase letters, digits and hyphens only.',
  },
  'admin_field_name_fr': {'fr': 'Nom (français)', 'en': 'Name (French)'},
  'admin_field_name_en': {'fr': 'Nom (anglais)', 'en': 'Name (English)'},
  'admin_field_city': {'fr': 'Ville', 'en': 'City'},
  'admin_field_category': {'fr': 'Catégorie', 'en': 'Category'},
  'admin_field_price_level': {'fr': 'Niveau de prix', 'en': 'Price level'},
  'admin_field_desc_fr': {
    'fr': 'Description (français)',
    'en': 'Description (French)',
  },
  'admin_field_desc_en': {
    'fr': 'Description (anglais)',
    'en': 'Description (English)',
  },
  'admin_field_hours_fr': {
    'fr': 'Horaires (français)',
    'en': 'Opening hours (French)',
  },
  'admin_field_hours_en': {
    'fr': 'Horaires (anglais)',
    'en': 'Opening hours (English)',
  },
  'admin_field_price_fr': {'fr': 'Tarif (français)', 'en': 'Price (French)'},
  'admin_field_price_en': {'fr': 'Tarif (anglais)', 'en': 'Price (English)'},
  'admin_field_address_fr': {
    'fr': 'Adresse (français)',
    'en': 'Address (French)',
  },
  'admin_field_address_en': {
    'fr': 'Adresse (anglais)',
    'en': 'Address (English)',
  },
  'admin_field_rating': {'fr': 'Note (0 à 5)', 'en': 'Rating (0 to 5)'},
  'admin_field_latitude': {'fr': 'Latitude', 'en': 'Latitude'},
  'admin_field_longitude': {'fr': 'Longitude', 'en': 'Longitude'},
  'admin_field_tags': {
    'fr': 'Tags (séparés par des virgules)',
    'en': 'Tags (comma-separated)',
  },
  'admin_field_image_url': {'fr': 'URL de la photo', 'en': 'Photo URL'},
  'admin_field_image_credit': {'fr': 'Crédit photo', 'en': 'Photo credit'},
  'admin_section_general': {
    'fr': 'Informations générales',
    'en': 'General information',
  },
  'admin_section_descriptions': {'fr': 'Descriptions', 'en': 'Descriptions'},
  'admin_section_practical': {
    'fr': 'Informations pratiques',
    'en': 'Practical information',
  },
  'admin_section_location': {
    'fr': 'Localisation et tags',
    'en': 'Location and tags',
  },
  'admin_section_photo': {'fr': 'Photo', 'en': 'Photo'},
  'admin_required_field': {
    'fr': 'Ce champ est obligatoire.',
    'en': 'This field is required.',
  },
  'admin_invalid_number': {
    'fr': 'Nombre invalide (vérifiez les bornes indiquées).',
    'en': 'Invalid number (check the indicated range).',
  },
  'admin_filter_all_places': {'fr': 'Tous les lieux', 'en': 'All places'},
  'admin_filter_all_languages': {
    'fr': 'Toutes les langues',
    'en': 'All languages',
  },
  'admin_chunks_empty_title': {
    'fr': 'Aucun passage RAG',
    'en': 'No RAG passages',
  },
  'admin_chunks_empty_body': {
    'fr': 'Aucun passage ne correspond à ce filtre.',
    'en': 'No passage matches this filter.',
  },
  'admin_add_chunk': {'fr': 'Nouveau passage', 'en': 'New passage'},
  'admin_edit_chunk': {'fr': 'Modifier le passage', 'en': 'Edit passage'},
  'admin_chunk_place': {'fr': 'Lieu', 'en': 'Place'},
  'admin_chunk_language': {'fr': 'Langue', 'en': 'Language'},
  'admin_chunk_content': {'fr': 'Contenu du passage', 'en': 'Passage content'},
  'admin_chunk_content_hint': {
    'fr': 'Texte source utilisé par l\'assistant pour ce lieu…',
    'en': 'Source text used by the assistant for this place…',
  },
  'admin_chunk_too_short': {
    'fr': 'Le passage doit contenir au moins 10 caractères.',
    'en': 'The passage must be at least 10 characters long.',
  },
  'admin_chunk_place_required': {
    'fr': 'Choisissez un lieu.',
    'en': 'Choose a place.',
  },
  'admin_chunk_no_places': {
    'fr': 'Créez d\'abord un lieu avant d\'ajouter un passage.',
    'en': 'Create a place first before adding a passage.',
  },
  'admin_lang_fr': {'fr': 'Français', 'en': 'French'},
  'admin_lang_en': {'fr': 'Anglais', 'en': 'English'},
  'admin_reviews_empty_title': {'fr': 'Aucun avis', 'en': 'No reviews'},
  'admin_reviews_empty_body': {
    'fr': 'Aucun avis à modérer pour le moment.',
    'en': 'No reviews to moderate yet.',
  },
  'admin_reviews_filter_all': {'fr': 'Tous', 'en': 'All'},
  'admin_reviews_filter_visible': {'fr': 'Visibles', 'en': 'Visible'},
  'admin_reviews_filter_hidden': {'fr': 'Masqués', 'en': 'Hidden'},
  'admin_review_status_visible': {'fr': 'Visible', 'en': 'Visible'},
  'admin_review_status_hidden': {'fr': 'Masqué', 'en': 'Hidden'},
  'admin_review_author_unknown': {
    'fr': 'Auteur inconnu',
    'en': 'Unknown author',
  },
  'admin_reviews_filter_empty': {
    'fr': 'Aucun avis ne correspond à ce filtre.',
    'en': 'No review matches this filter.',
  },

  // Divers
  'supabase_connecting': {
    'fr': 'Connexion à Supabase…',
    'en': 'Connecting to Supabase…',
  },
  'supabase_connection_error': {
    'fr': 'Impossible de joindre Supabase. Vérifiez votre connexion internet puis réessayez.',
    'en': 'Unable to reach Supabase. Check your internet connection and try again.',
  },
  'supabase_missing_config': {
    'fr': 'Configuration Supabase absente. Relancez avec --dart-define=SUPABASE_URL et --dart-define=SUPABASE_PUBLISHABLE_KEY (clé publique, jamais de secret).',
    'en': 'Missing Supabase configuration. Run with --dart-define=SUPABASE_URL and --dart-define=SUPABASE_PUBLISHABLE_KEY (public key, never a secret).',
  },
  'retry': {'fr': 'Réessayer', 'en': 'Try again'},
  'error_network': {
    'fr': 'Connexion impossible. Vérifiez votre connexion internet puis réessayez.',
    'en': 'Connection failed. Check your internet connection and try again.',
  },
  'error_generic': {
    'fr': 'Une erreur est survenue. Réessayez.',
    'en': 'Something went wrong. Please retry.',
  },
  'error_invalid_email': {
    'fr': 'Adresse e-mail invalide.',
    'en': 'Invalid email address.',
  },
  'error_password_short': {
    'fr': 'Mot de passe trop court (6 caractères minimum).',
    'en': 'Password too short (6 characters minimum).',
  },
  'error_password_mismatch': {
    'fr': 'Les mots de passe ne correspondent pas.',
    'en': 'Passwords do not match.',
  },
  'error_password_confirm_required': {
    'fr': 'Veuillez confirmer le mot de passe.',
    'en': 'Please confirm your password.',
  },
  'password_confirm_hint': {
    'fr': 'Ressaisissez votre mot de passe',
    'en': 'Re-enter your password',
  },
  'show_password': {'fr': 'Afficher le mot de passe', 'en': 'Show password'},
  'hide_password': {'fr': 'Masquer le mot de passe', 'en': 'Hide password'},
  'error_account_exists': {
    'fr': 'Un compte existe déjà avec cet e-mail (mode démo local).',
    'en': 'An account already exists with this email (local demo mode).',
  },
  'error_wrong_credentials': {
    'fr': 'E-mail ou mot de passe incorrect.',
    'en': 'Incorrect email or password.',
  },
  'error_no_account': {
    'fr': 'Aucun compte démo pour cet e-mail. Créez un compte.',
    'en': 'No demo account for this email. Please sign up.',
  },
  'saved_snackbar': {
    'fr': 'Préférences enregistrées.',
    'en': 'Preferences saved.',
  },
  'review_published_snackbar': {
    'fr': 'Merci ! Votre avis a été publié.',
    'en': 'Thank you! Your review was published.',
  },
  'loading': {'fr': 'Chargement…', 'en': 'Loading…'},
  'app_tagline': {
    'fr': 'Casablanca · Marrakech · Tanger · Fès · Rabat · Agadir',
    'en': 'Casablanca · Marrakech · Tangier · Fès · Rabat · Agadir',
  },
  'auth_panel_title': {
    'fr': 'Le Maroc, lieu par lieu',
    'en': 'Morocco, place by place',
  },
  'auth_panel_caption': {
    'fr': 'Six villes, 55 lieux et un assistant qui cite ses sources.',
    'en': 'Six cities, 55 places and an assistant that cites its sources.',
  },
};

extension AppLocalizationsX on BuildContext {
  bool get isEn => watch<AppState>().preferences.language == 'en';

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

  /// Chaîne avec variables `{nom}` remplacées (écoute active).
  String trArgs(String key, Map<String, String> args) {
    var value = tr(key);
    for (final entry in args.entries) {
      value = value.replaceAll('{${entry.key}}', entry.value);
    }
    return value;
  }

  /// Variante sans écoute de [trArgs] (pour les callbacks).
  String trArgsPeek(String key, Map<String, String> args) {
    var value = trPeek(key);
    for (final entry in args.entries) {
      value = value.replaceAll('{${entry.key}}', entry.value);
    }
    return value;
  }
}
