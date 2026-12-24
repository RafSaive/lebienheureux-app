/// Le nettoyeur de liens du Labo, porté depuis la page du site
/// (https://lebienheureux.be/nettoyeur-de-liens/). Mêmes règles, mêmes
/// explications : à corriger aux deux endroits, et dans
/// `ios/PartagerLabo/Nettoyeur.swift`.
library;

class Traceur {
  const Traceur(this.nom, this.qui, this.explication);

  final String nom;
  final String qui;
  final String explication;
}

class LienNettoye {
  const LienNettoye({
    required this.original,
    required this.propre,
    this.retires = const [],
    this.gardes = const [],
    this.notes = const [],
    this.inconnus = const [],
    this.raccourci = false,
  });

  final String original;
  final Uri propre;
  final List<Traceur> retires;

  /// Paramètres utiles, laissés en place (nom, rôle).
  final List<(String, String)> gardes;
  final List<String> notes;
  final List<String> inconnus;

  /// La destination est cachée derrière un service comme bit.ly.
  final bool raccourci;

  bool get change => original != propre.toString();

  /// Le nom du site où mène le lien, sans « www. ».
  String get site => propre.host.replaceFirst(RegExp(r'^www\.'), '');
}

const _campagne = (
  'Étiquette de campagne (Google Analytics et autres outils de statistiques)',
  'Dit au site d’où vous venez : quel réseau, quelle lettre d’information, '
      'quelle publicité.',
);

const _traceurs = <String, (String, String)>{
  'utm_source': _campagne,
  'utm_medium': _campagne,
  'utm_campaign': _campagne,
  'utm_term': _campagne,
  'utm_content': _campagne,
  'utm_id': _campagne,
  'fbclid': (
    'Facebook (Meta)',
    'Identifiant de clic : permet de relier votre visite à un clic fait sur '
        'Facebook.',
  ),
  'gclid': _googleAds,
  'gclsrc': _googleAds,
  'gbraid': _googleAds,
  'wbraid': _googleAds,
  'dclid': (
    'Google (publicités display)',
    'Identifiant de clic sur une bannière publicitaire.',
  ),
  'msclkid': (
    'Microsoft Advertising (Bing)',
    'Identifiant de clic : relie votre visite à une publicité Bing.',
  ),
  'twclid': (
    'X (publicités)',
    'Identifiant de clic : relie votre visite à une publicité X.',
  ),
  'ttclid': (
    'TikTok (publicités)',
    'Identifiant de clic : relie votre visite à une publicité TikTok.',
  ),
  'li_fat_id': ('LinkedIn', 'Identifiant de clic LinkedIn.'),
  'igsh': _instagram,
  'igshid': _instagram,
  'si': (
    'YouTube, Spotify',
    'Code de partage ajouté à chaque lien copié ; selon plusieurs analyses, '
        'il peut relier le lien à la personne qui l’a partagé.',
  ),
  'mc_cid': _mailchimp,
  'mc_eid': _mailchimp,
  'yclid': ('Yandex, Yahoo! Japan', 'Identifiant de clic publicitaire.'),
};

const _googleAds = (
  'Google Ads',
  'Identifiant de clic : relie votre visite à une publicité Google.',
);
const _instagram = (
  'Instagram',
  'Code ajouté quand on partage un lien depuis Instagram ; la page s’ouvre '
      'sans lui.',
);
const _mailchimp = (
  'Mailchimp',
  'Identifiants de la lettre d’information et de son destinataire.',
);

const _surX = <String, String>{
  's':
      'Comment le lien a été copié : 20 depuis la version web, 21 depuis iOS, '
      'etc.',
  't':
      'Code qui change à chaque copie du même lien ; son rôle exact reste '
      'inconnu.',
};

const _utiles = <String, Map<String, String>>{
  'youtube.com': {
    'v': 'l’identifiant de la vidéo',
    't': 'le moment où démarre la vidéo',
    'list': 'la playlist',
  },
  'youtu.be': {'t': 'le moment où démarre la vidéo'},
};

final _detours = [
  (
    hote: RegExp(r'(^|\.)google\.[a-z.]+$'),
    chemin: RegExp(r'^/url$'),
    cles: const ['q', 'url'],
    qui: 'Google',
  ),
  (
    hote: RegExp(r'^lm?\.facebook\.com$'),
    chemin: RegExp(r'^/l\.php$'),
    cles: const ['u'],
    qui: 'Facebook',
  ),
  (
    hote: RegExp(r'^l\.instagram\.com$'),
    chemin: RegExp(r'^/?$'),
    cles: const ['u'],
    qui: 'Instagram',
  ),
  (
    hote: RegExp(r'(^|\.)youtube\.com$'),
    chemin: RegExp(r'^/redirect$'),
    cles: const ['q'],
    qui: 'YouTube',
  ),
];

final _raccourcis = RegExp(
  r'^(t\.co|bit\.ly|tinyurl\.com|goo\.gl|ow\.ly|buff\.ly|lnkd\.in|amzn\.to|'
  r'vm\.tiktok\.com|is\.gd|rebrand\.ly|shorturl\.at)$',
);

final _adresse = RegExp('https?://[^\\s<>"\']+', caseSensitive: false);

/// Nettoie le premier lien trouvé dans [texte], ou null s'il n'y en a pas.
LienNettoye? nettoyerLien(String texte) {
  final original = _adresse.firstMatch(texte)?.group(0);
  if (original == null) return null;
  var u = Uri.tryParse(original);
  if (u == null || u.host.isEmpty) return null;

  final notes = <String>[];
  for (var i = 0; i < 3; i++) {
    final courant = u!;
    final detour = _detours
        .where(
          (d) =>
              d.hote.hasMatch(courant.host) && d.chemin.hasMatch(courant.path),
        )
        .firstOrNull;
    if (detour == null) break;
    final cible = [for (final cle in detour.cles) ?courant.queryParameters[cle]]
        .where((c) => c.isNotEmpty)
        .firstOrNull;
    if (cible == null || !cible.toLowerCase().startsWith(RegExp('https?://'))) {
      break;
    }
    final suite = Uri.tryParse(cible);
    if (suite == null || suite.host.isEmpty) break;
    notes.add(
      'Ce lien faisait un détour par ${detour.qui}, qui enregistre votre clic '
      'avant de vous renvoyer. Voici la vraie destination.',
    );
    u = suite;
  }

  final lien = u!;
  final hote = lien.host.replaceFirst(RegExp(r'^(www|m|mobile)\.'), '');
  final surX =
      (hote == 'x.com' || hote == 'twitter.com') &&
      lien.path.contains('/status/');
  final utiles = _utiles[hote] ?? const {};

  final retires = <Traceur>[];
  final gardes = <(String, String)>[];
  final inconnus = <String>[];
  final reste = <String, List<String>>{};
  for (final MapEntry(key: nom, value: valeurs)
      in lien.queryParametersAll.entries) {
    final connu =
        _traceurs[nom.toLowerCase()] ??
        (nom.toLowerCase().startsWith('utm_') ? _campagne : null);
    if (utiles[nom] case final role?) {
      gardes.add((nom, role));
      reste[nom] = valeurs;
    } else if (surX) {
      retires.add(
        Traceur(
          nom,
          'X',
          _surX[nom] ??
              'Code ajouté au partage d’une publication X ; la publication '
                  's’ouvre sans lui.',
        ),
      );
    } else if (connu != null) {
      retires.add(Traceur(nom, connu.$1, connu.$2));
    } else {
      inconnus.add(nom);
      reste[nom] = valeurs;
    }
  }

  final raccourci = _raccourcis.hasMatch(hote);
  // L'adresse n'est réécrite que si un morceau part : on ne touche pas à
  // l'encodage d'un lien déjà propre.
  final propre = retires.isEmpty
      ? lien
      : Uri(
          scheme: lien.scheme,
          userInfo: lien.userInfo,
          host: lien.host,
          port: lien.hasPort ? lien.port : null,
          path: lien.path,
          queryParameters: reste.isEmpty ? null : reste,
          fragment: lien.hasFragment ? lien.fragment : null,
        );
  return LienNettoye(
    original: original,
    propre: propre,
    retires: retires,
    gardes: gardes,
    notes: notes,
    inconnus: inconnus,
    raccourci: raccourci,
  );
}
