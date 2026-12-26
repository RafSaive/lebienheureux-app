import '../util/html_text.dart';

/// Remplace ce qui ne se dit pas : commandes, chemins, adresses à rallonge.
///
/// Même règle que pour Estelle (`tool/code_a_dire.py`), avec les mêmes
/// exemples (`test/code_a_dire.json`) : on change les deux ensemble.
abstract final class CodeADire {
  static const lignes = '<p>Les lignes à recopier sont dans l’article.</p>';
  static const encore = '<p>À recopier depuis l’article.</p>';

  /// Le même HTML, où chaque commande est remplacée par ce qu'on en dit.
  static String remplacer(String html) {
    var annonces = 0, etape = false;
    // Une seule annonce par étape, donc entre deux intertitres.
    String bloc(Match m) {
      if (m[0]!.startsWith('<h')) {
        etape = false;
        return m[0]!;
      }
      if (m[3] != null) {
        if (_dire(decodeEntities(m[4]!).trim(), '').$2 == null) return m[0]!;
      } else if (!m[1]!.contains('code') && !m[2]!.contains('<code')) {
        return '<p>${m[2]}</p>';
      }
      if (etape) return '';
      etape = true;
      return annonces++ == 0 ? lignes : encore;
    }

    return html
        .replaceAllMapped(_bloc, bloc)
        .replaceAllMapped(_code, _remplacer)
        // « l'adresse indiquée dans l'article ou l'adresse indiquée… »
        .replaceAllMapped(_deuxFois, (m) => m[1]!);
  }

  /// « lebienheureux.be/une » : le nom, puis un mot court, jamais plus.
  static String adresses(String texte) => texte.replaceAllMapped(_url, (m) {
    final fin = m[2] ?? '';
    final suite = fin.replaceFirst(RegExp(r'[.!?…]+$'), '');
    final point = fin.substring(suite.length);
    final mot = suite.replaceAll(RegExp(r'^/+|/+$'), '');
    return RegExp(r'^[a-zà-ÿ-]{2,14}$').hasMatch(mot)
        ? '${m[1]}, barre oblique, $mot$point'
        : '${m[1]}$point';
  });

  static final _bloc = RegExp(
    r'<h[1-6]\b|<pre\b([^>]*)>(.*?)</pre>|'
    // Un paragraphe ou une puce qui n'est qu'une commande.
    r'<(p|li)\b[^>]*>\s*<code\b[^>]*>([^<]*)</code>\s*[.;:]?\s*</\3>',
    dotAll: true,
  );
  static final _code = RegExp(
    r'((?:[\p{L}\p{N}_’\x27-]+ ?(?:: ?)?)?)<code\b[^>]*>(.*?)</code>',
    dotAll: true,
    unicode: true,
  );
  static final _balise = RegExp(r'<[^>]*>');

  static const _signes = {
    '#': 'dièse',
    ':': 'deux-points',
    '/': 'barre oblique',
    r'\': 'barre oblique inverse',
    '_': 'tiret bas',
    '-': 'tiret',
    '*': 'astérisque',
    '@': 'arobase',
    '.': 'point',
    '|': 'barre verticale',
    '~': 'tilde',
    '&': 'et commercial',
    r'$': 'dollar',
  };

  /// Le mot qui précède annonce déjà la chose : on ne la nomme pas deux fois.
  static final _annonce = RegExp(
    r'^(?:.*[’\x27])?(?:(adresse|branche|clé|commande|erreur|instruction|ligne|'
    r'option|valeur|variable)|chemin|code|dépôt|dossier|fichier|nom|paquet|'
    r'paramètre|port|processus|réglage|répertoire|script|serveur|site)(s?)$',
    caseSensitive: false,
    dotAll: true,
  );

  /// « saisissez /dev/net/tun » : là, le dernier morceau ne suffit pas.
  static final _aTaper = RegExp(
    r'^(?:tapez|saisissez|entrez|ouvrez|indiquez|collez|copiez|(?:re)?cherchez)$',
    caseSensitive: false,
  );

  static final _commande = RegExp(
    r'^(?:sudo|apt|apt-get|dpkg|dnf|pacman|yay|snap|flatpak|brew|winget|choco|'
    r'scoop|npm|npx|pnpm|bun|pip|pipx|uv|uvx|cargo|go|docker|podman|kubectl|git|'
    r'gh|curl|wget|ssh|scp|rsync|dig|nslookup|ping|traceroute|netstat|ss|ip|'
    r'systemctl|journalctl|service|chmod|chown|cp|mv|rm|ls|cd|cat|grep|tail|'
    r'echo|export|nano|vim|bash|start|robocopy|python3?|node|ollama|adb|fastboot|'
    r'defaults|powershell|pwsh|reg|sfc|dism|chkdsk|diskutil|softwareupdate)\s',
  );
  static final _adresse = RegExp(
    r'^[a-z][a-z0-9+.-]*://([^/\s:?#]+)(/?)(.*)$',
    dotAll: true,
    caseSensitive: false,
  );
  static final _domaine = RegExp(
    r'\.(?:be|eu|fr|com|org|net|io|app|dev|gov|works)$',
  );
  static final _plage = RegExp(r'^(\d+(?:\.(?:\d+|x)){2,3})/(\d+)$');

  /// Un nom court, tel qu'il se dit.
  static String _nom(String brut) {
    final t = brut
        .replaceAll(RegExp(r'^(?:--?|:)(?=\w)|:$|\(\)$'), '')
        .replaceAll(RegExp(r'_|(?<=\w):(?=\w)'), ' ')
        .replaceAll('*', 'astérisque')
        .replaceFirst(RegExp(r'^\.(?=\w)'), 'point ');
    if (_domaine.hasMatch(t) || t.contains('@')) return t;
    return t.replaceAll(RegExp(r'(?<=\w)\.(?=[A-Za-z]{2})'), ' point ');
  }

  /// Un identifiant que personne ne lirait à voix haute.
  static bool _rallonge(String t) =>
      '_'.allMatches(t).length > 1 ||
      t.length > 28 ||
      RegExp(r'\.(?=[A-Za-z])').allMatches(t).length > 2 ||
      (t.isNotEmpty &&
          '-'.allMatches(t, 1).length > 1 &&
          t.contains(RegExp(r'\d'))) ||
      RegExp(r'^0x[0-9a-fA-F]{5,}$').hasMatch(t);

  /// Ce qu'on dit à la place, et la marque du genre ; sans genre, on le lit.
  static (String, String?) _dire(String t, String avant) {
    if (_signes[t] case final signe?) return (signe, null);
    if (_adresse.firstMatch(t) case final m?) {
      final hote = m[1]!;
      final seul =
          m[3]!.isEmpty &&
          hote.contains('.') &&
          !hote.contains(RegExp(r'\.[xyz]\b|_'));
      return seul ? (_nom(hote), null) : ('adresse', 'e');
    }
    if (_plage.firstMatch(t) case final m?) {
      return ('${m[1]}, barre oblique, ${m[2]}', null);
    }
    if (!t.contains(RegExp(r'[\p{L}\p{N}_]', unicode: true)) ||
        t.contains(RegExp(r'[{}\[\];]|^\$\('))) {
      return ('code', '');
    }
    if (_commande.hasMatch(t) ||
        t.contains(RegExp(r'\s--?\w|[|<>`]|&&|\$\('))) {
      return ('commande', 'e');
    }
    if (t.contains(RegExp(r'\w ?= ?\S'))) return ('réglage', '');
    if (t.contains('@')) return (t, null);
    if (t.contains(RegExp(r'[/\\]')) && !t.contains(' ')) {
      final morceaux = t.split(RegExp(r'[/\\]')).where((x) => x.isNotEmpty);
      if (_aTaper.hasMatch(avant) || morceaux.isEmpty) {
        final chemin = t.contains(RegExp(r'^(?:[~.%]*[/\\]|\w:)'));
        return (chemin ? 'chemin' : 'nom', '');
      }
      // Un dossier se dit en entier, un fichier par son nom.
      final dossier = t.endsWith('/') || t.endsWith(r'\');
      final dits = dossier && morceaux.length < 4 ? morceaux : [morceaux.last];
      if (dits.any((x) => _rallonge(x) || !RegExp(r'^[\w.-]+$').hasMatch(x))) {
        return ('nom', '');
      }
      return (dits.map(_nom).join(' '), null);
    }
    if (!t.contains(' ') && _rallonge(t)) return ('nom', '');
    return (_nom(t), null);
  }

  static String _remplacer(Match m) {
    final avant = m[1]!;
    final dit = decodeEntities(m[2]!.replaceAll(_balise, '')).trim();
    if (dit.isEmpty) return avant;
    final mot = avant.replaceFirst(RegExp(r'[ :]+$'), '');
    final (nom, genre) = _dire(dit, mot);
    if (genre == null) {
      return avant +
          nom
              .replaceAll('&', '&amp;')
              .replaceAll('<', '&lt;')
              .replaceAll('>', '&gt;');
    }
    if (_annonce.firstMatch(mot) case final a?) {
      return '$mot indiqué${a[1] == null ? '' : 'e'}${a[2]} dans l’article';
    }
    final suite = '$nom indiqué$genre dans l’article';
    final article = 'aeiou'.contains(nom[0])
        ? 'l’'
        : genre.isEmpty
        ? 'le '
        : 'la ';
    final le = article == 'le ';
    final remplace = switch (mot.toLowerCase()) {
      'un' || 'une' => '${genre.isEmpty ? 'un' : 'une'} $suite',
      'le' || 'la' => '$article$suite',
      'du' || 'de' => '${le ? 'du ' : 'de $article'}$suite',
      'au' || 'à' => '${le ? 'au ' : 'à $article'}$suite',
      _ => null,
    };
    if (remplace == null) {
      final verbe = nom == 'commande' && mot.toLowerCase() == 'ouvrez'
          ? '${mot[0] == 'O' ? 'L' : 'l'}ancez '
          : avant;
      return '$verbe$article$suite';
    }
    return mot[0] == mot[0].toUpperCase()
        ? remplace[0].toUpperCase() + remplace.substring(1)
        : remplace;
  }

  static final _deuxFois = RegExp(
    r'(([\p{L}\p{N}_]+?)s? (indiquée?)s? dans l’article)'
    r'(?:(?:,| ou| et|, puis) (?:l’|la |le )\2 \3 dans l’article)+',
    unicode: true,
  );
  static final _url = RegExp(
    r'(?<![\p{L}\p{N}_@/])(?:https?://)?(?:www\.)?'
    r'((?:[\p{L}\p{N}_-]+\.)+(?:be|eu|com|org|net|gov|fr|io|app|dev))'
    r'(/[^\s,;)»]*)?(?![\p{L}\p{N}_])',
    unicode: true,
  );
}
