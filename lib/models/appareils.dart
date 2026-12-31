import 'article.dart';

/// Ce qu'un lecteur peut avoir chez lui et que le journal sait reconnaître
/// dans ses articles.
class Appareil {
  const Appareil(
    this.id,
    this.nom,
    this.famille, {
    this.mots = const [],
    this.etiquettes = const [],
  });

  final String id;
  final String nom;
  final String famille;

  /// Mots cherchés dans le titre et le chapô, en entier et sans tenir compte
  /// des majuscules.
  final List<String> mots;

  /// Étiquettes WordPress posées par la rédaction : elles suffisent quand un
  /// seul appareil est possible (opérateurs).
  final List<int> etiquettes;

  bool dans(Article a) {
    if (etiquettes.any(a.tagIds.contains)) return true;
    final texte = '${a.title} ${a.excerpt}'.toLowerCase();
    return mots.any((m) => _motEntier(texte, m));
  }

  static bool _motEntier(String texte, String mot) {
    var i = texte.indexOf(mot);
    while (i >= 0) {
      final avant = i == 0 ? '' : texte[i - 1];
      final fin = i + mot.length;
      final apres = fin >= texte.length ? '' : texte[fin];
      if (!_lettre.hasMatch(avant) && !_lettre.hasMatch(apres)) return true;
      i = texte.indexOf(mot, i + 1);
    }
    return false;
  }

  static final _lettre = RegExp(r'[\p{L}\p{N}]', unicode: true);
}

const _telephones = 'Téléphones et tablettes';
const _ordinateurs = 'Ordinateurs';
const _services = 'Services et applis';
const _operateurs = 'Opérateurs';
const _maison = 'À la maison';

const appareils = [
  Appareil('iphone', 'iPhone', _telephones, mots: ['iphone', 'ios']),
  Appareil('ipad', 'iPad', _telephones, mots: ['ipad', 'ipados']),
  Appareil('android', 'Android', _telephones, mots: ['android', 'pixel']),
  Appareil(
    'samsung',
    'Samsung',
    _telephones,
    mots: ['samsung', 'galaxy', 'smartthings'],
  ),
  Appareil('windows', 'Windows', _ordinateurs, mots: ['windows', 'edge']),
  Appareil('mac', 'Mac', _ordinateurs, mots: ['mac', 'macbook', 'macos']),
  Appareil('linux', 'Linux', _ordinateurs, mots: ['linux', 'ubuntu', 'debian']),
  Appareil('gmail', 'Gmail', _services, mots: ['gmail']),
  Appareil(
    'microsoft365',
    'Outlook et Microsoft 365',
    _services,
    mots: ['outlook', 'microsoft 365', 'office', 'copilot'],
  ),
  Appareil('whatsapp', 'WhatsApp', _services, mots: ['whatsapp']),
  Appareil(
    'meta',
    'Facebook et Instagram',
    _services,
    mots: ['facebook', 'instagram', 'meta'],
  ),
  Appareil('chrome', 'Chrome', _services, mots: ['chrome']),
  Appareil('firefox', 'Firefox', _services, mots: ['firefox']),
  Appareil('chatgpt', 'ChatGPT', _services, mots: ['chatgpt']),
  Appareil('wordpress', 'WordPress', _services, mots: ['wordpress']),
  Appareil('itsme', 'itsme', _services, mots: ['itsme']),
  Appareil(
    'proximus',
    'Proximus',
    _operateurs,
    mots: ['proximus', 'skynet', 'scarlet'],
    etiquettes: [30],
  ),
  Appareil(
    'orange',
    'Orange et VOO',
    _operateurs,
    mots: ['orange belgium', 'voo'],
    etiquettes: [31],
  ),
  Appareil(
    'telenet',
    'Telenet et BASE',
    _operateurs,
    mots: ['telenet'],
    etiquettes: [32],
  ),
  Appareil('digi', 'DIGI', _operateurs, mots: ['digi'], etiquettes: [33]),
  Appareil('shelly', 'Shelly', _maison, mots: ['shelly']),
  Appareil(
    'homeassistant',
    'Home Assistant',
    _maison,
    mots: ['home assistant'],
  ),
  Appareil('tplink', 'TP-Link', _maison, mots: ['tp-link', 'archer', 'deco']),
  Appareil('synology', 'NAS', _maison, mots: ['nas', 'synology', 'qnap']),
  Appareil('sonos', 'Sonos', _maison, mots: ['sonos']),
  Appareil(
    'console',
    'PlayStation, Xbox, Switch',
    _maison,
    mots: ['playstation', 'ps5', 'xbox', 'nintendo', 'switch 2'],
  ),
];

Appareil? appareil(String id) {
  for (final a in appareils) {
    if (a.id == id) return a;
  }
  return null;
}

/// Les appareils de [choix] dont parle l'article.
List<Appareil> appareilsConcernes(Article a, Set<String> choix) => [
  for (final ap in appareils)
    if (choix.contains(ap.id) && ap.dans(a)) ap,
];

final _signal = RegExp(
  'faille|mise à jour|mises à jour|mettre à jour|corrig|exploit|pirat|vol[ée]|'
  'fuite|arnaque|panne|coupe|arrêt|s’éteint|s\'éteint|payant|prix|augment|'
  'hausse|gratuit|réglage|désactiv|activer|installer|mot de passe|'
  'mots de passe|avant le|échéance|avant de|chiffrement|concerné|change',
  caseSensitive: false,
);

/// Un article qui demande peut-être un geste : faille, mise à jour, coupure,
/// prix. La simple mention d'une marque ne suffit pas.
bool demandeUnGeste(Article a) =>
    a.categoryIds.contains(5) || _signal.hasMatch('${a.title} ${a.excerpt}');

/// Une faille urgente : la seule chose qui peut sonner en dehors des rappels.
final _urgence = RegExp(
  'déjà exploitée|faille exploitée|exploitée contre|pirat|failles? critiques?|'
  'mettre à jour|mise à jour à faire',
  caseSensitive: false,
);

bool estUrgent(Article a) => _urgence.hasMatch('${a.title} ${a.excerpt}');
