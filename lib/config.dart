/// Réglages à adapter si le site change d'adresse, de menu ou de rubriques.
abstract final class AppConfig {
  static const appName = 'Le Bien Heureux';
  static const tagline = 'L’essentiel geek, le temps d’une pause.';

  /// Adresse du site WordPress (sans slash final).
  static const siteUrl = 'https://lebienheureux.be';

  /// Adresse courte du journal, suivie du numéro de l'article.
  static const siteCourt = 'https://cest.lu';

  /// Racine de l'API REST WordPress.
  static const apiRoot = '$siteUrl/wp-json/wp/v2';

  /// Nombre d'articles chargés par page.
  static const perPage = 10;

  /// La une en charge un peu plus : de quoi composer une pause de dix minutes
  /// et emporter toute l'édition du jour.
  static const perPageUne = 20;

  /// Rubriques du bandeau de navigation (slugs WordPress), comme le menu du site.
  static const navRubriques = ['actualites', 'bien-explique', 'pratique'];

  /// Blocs de rubrique affichés sur la une, dans l'ordre du site.
  static const homeSections = ['bien-explique', 'ia-encore', 'pratique'];

  /// Pages du site lisibles dans l'app (slug, titre).
  static const pages = [
    ('le-bien-heureux', 'Le Bien Heureux ?'),
    ('a-propos', 'À propos'),
    pageViePrivee,
  ];

  /// La politique de confidentialité, celle du site et de l'app. Apple et
  /// Google demandent qu'elle se trouve facilement dans l'app.
  static const pageViePrivee = (
    'mentions-legales',
    'Mentions légales et vie privée',
  );

  /// Page où la rédaction peut tenir la liste « À faire avant le… » (voir
  /// `Echeance.lirePage`). Tant qu'elle n'existe pas, l'app utilise sa propre
  /// liste, `assets/donnees/echeances.json`.
  static const pageEcheances = 'a-faire-avant-le';

  /// L'Umami du site, où l'app ajoute ses propres unités (voir `Compteur`).
  /// L'adresse et le numéro de site sont ceux du code public des pages.
  static const compteurUrl = 'https://lbh.saive.org/api/lecture';
  static const compteurSite = 'b54eceec-3799-4efc-8d7a-a475d5f3f0ca';
  static const compteurHote = 'app.lebienheureux.be';

  /// La boîte des lecteurs : questions, erreurs, alertes.
  static const adresseCapybara = 'capibara@lebienheureux.be';

  /// Le formulaire de contact reste sur le site.
  static const contactUrl = '$siteUrl/contact/';

  /// Ancre du formulaire d'inscription à la newsletter gratuite, présent
  /// sous chaque article du site. Dans l'app, on ne parle jamais d'« abonnement ».
  static const newsletterAnchor = '#mp_form_below_posts1';
}
