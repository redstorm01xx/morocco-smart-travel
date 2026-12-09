import '../models/review.dart';

/// Avis d'exemple affichés sur certaines fiches en mode démo local.
/// En production, les avis proviennent de la table Supabase `reviews` (F08).
final List<Review> seedReviews = [
  Review(
    id: 'seed-1',
    placeId: 'jemaa-el-fna',
    author: 'sophie.m@example.com',
    rating: 5,
    comment:
        'Une ambiance incroyable le soir entre les stands de grillades et les conteurs. À vivre au moins une fois !',
    createdAt: DateTime(2026, 9, 12),
  ),
  Review(
    id: 'seed-2',
    placeId: 'jemaa-el-fna',
    author: 'yassine@exemple.ma',
    rating: 4,
    comment:
        'Très animé, prévoir de marchander doucement et de goûter le jus d\'orange frais.',
    createdAt: DateTime(2026, 10, 3),
  ),
  Review(
    id: 'seed-3',
    placeId: 'mosquee-hassan-ii',
    rating: 5,
    author: 'claire.d@example.com',
    comment:
        'La visite guidée vaut vraiment le détour : architecture impressionnante face à l\'océan.',
    createdAt: DateTime(2026, 9, 28),
  ),
  Review(
    id: 'seed-4',
    placeId: 'kasbah-oudayas',
    rating: 5,
    author: 'omar.b@example.com',
    comment:
        'Les ruelles bleues et blanches sont magnifiques et la vue sur Salé au coucher du soleil est inoubliable.',
    createdAt: DateTime(2026, 11, 8),
  ),
  Review(
    id: 'seed-5',
    placeId: 'tannerie-chouara',
    rating: 4,
    author: 'julia.k@example.de',
    comment:
        'On observe le travail des tanneurs depuis les terrasses : une expérience unique, odeurs fortes mais passionnantes.',
    createdAt: DateTime(2026, 10, 19),
  ),
  Review(
    id: 'seed-6',
    placeId: 'plage-agadir',
    rating: 5,
    author: 'mehdi.r@example.com',
    comment:
        'Plage immense et propre, parfaite pour une longue promenade en fin de journée.',
    createdAt: DateTime(2026, 11, 21),
  ),
];
