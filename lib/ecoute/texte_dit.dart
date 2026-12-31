/// Ce qu'une phrase écrite devient quand on la dit : sans numéro de faille,
/// sans renvoi vers un autre article, sans commentaire d'image.
///
/// Mêmes règles que le programme de Julie, sur le Mac, avec les mêmes exemples
/// (`test/texte_dit.json`) : on change les deux ensemble.
abstract final class TexteDit {
  // Un lien garde ses bornes le temps du tri : une parenthèse qui ne contient
  // qu'un lien ne se dit pas.
  static const _lien = '\x01', _finLien = '\x02';
  static const _interne = '\x04', _finInterne = '\x05';

  static final _ancre = RegExp(
    r'<a\b([^>]*)>(.*?)</a>',
    dotAll: true,
    caseSensitive: false,
  );
  static final _duJournal = RegExp(
    r'\bhref=.https?://(?:www\.)?lebienheureux\.be/(?!wp-content)',
    caseSensitive: false,
  );

  /// Le même HTML, où chaque lien n'est plus que son texte entre deux bornes.
  static String borner(String html) => html.replaceAllMapped(
    _ancre,
    (m) => _duJournal.hasMatch(m[1]!)
        ? '$_interne${m[2]}$_finInterne'
        : '$_lien${m[2]}$_finLien',
  );

  /// La phrase à dire, ou une chaîne vide s'il n'en reste rien.
  static String phrase(String texte) {
    var t = texte.replaceAll(_blancs, ' ').replaceAll("'", '’').trim();
    // « un fichier .zip » se dit « un fichier zip ».
    t = t.replaceAll(_extension, '');
    t = _chemins(_sansFaille(t)).replaceAllMapped(
      _parentheseLiee,
      (m) =>
          _annonce.hasMatch(m[1]!.replaceAll(_unLien, '').trim()) ? '' : m[0]!,
    );
    return _alleger(t.trim()).replaceAll(_bornes, '').trim();
  }

  static RegExp _re(String motif, {bool casse = true}) =>
      RegExp(motif, unicode: true, caseSensitive: casse);

  static final _blancs = _re(r'\s+');
  static final _bornes = _re(r'[\x01\x02\x04\x05]');
  static final _unLien = _re(r'[\x01\x04][^\x02\x05]*[\x02\x05]');

  /// Une lettre ou un chiffre, accents compris ; début et fin de mot.
  static const _m = r'[\p{L}\p{N}_]';
  static const _debut = '(?<!$_m)', _fin = '(?!$_m)';

  static final _extension = _re(
    '(?<![\\p{L}\\p{N}_.…])\\.'
    '(?!(?:be|eu|com|org|net|gov|fr|io|app|git)$_fin)'
    '(?=[a-z][a-z0-9]{1,11}$_fin)',
  );
  static final _parentheseLiee = _re(
    r'\s*\(([^()]*[\x01\x04][^\x02\x05]*[\x02\x05][^()]*)\)',
  );
  static final _annonce = _re(
    r'^(?:on (?:en a|en avait|l’avait|l’a)[^:()]*:|'
    r'on en (?:a|avait|parlait)(?: déjà| aussi)*(?: parlé)?|'
    r'voir|lire|et|,|;|\s)*$',
    casse: false,
  );

  // ---------- les numéros de faille ----------

  static const _numero =
      r'(?:\x01\s*)?CVE[-\u2011\s]\d{4}[-\u2011]\d{3,}(?:\s*\x02)?';
  static const _cve =
      '$_numero(?:(?:\\s*,\\s*|\\s+et\\s+|\\s+ou\\s+)(?:(?:la|les|le)\\s+)?'
      '(?:$_numero|[-\\u2011]\\d{4,}))*';

  /// La suite qui se rattache à la faille, et garde donc sa virgule.
  static const _suite =
      '(?:$_m+(?:ée?s?|ies?|ues?|ertes?|ites?)$_fin|qu’|'
      '(?:qui|que|dont|où|une?|deux|trois|via|avec|dans|sur|au|aux|chez|selon|'
      'et|mais|elles?|ils?|on|ce|cette)$_fin)';
  static const _reference =
      ',?\\s*(?:(?:(?:référenc|numérot|catalogu|identifi|enregistr)ée?s?|'
      'connues?(?= sous)|suivies?)(?: sous)?'
      '(?: (?:le numéro|la référence|l’identifiant|les numéros|'
      'les références))?|'
      'sous (?:la référence|le numéro)|'
      'de son vrai nom|(?:de|du) (?:numéro|type))\\s+$_cve';
  static const _nature =
      '(?:(?:nouvelle|nouveau|autre|seconde|troisième) )?'
      '(?:faille|contournement|fonction|vulnérabilité|bug|défaut)$_fin';
  // Pas entre deux numéros d'une même liste.
  static const _apresMot = '(?<=[\\p{L}\\p{N}_»\\x02])(?<!$_numero)';

  /// « CVE-2026-1001 et -1002 » : deux failles.
  static final _finDeNumero = _re(r'[-\u2011]\d{3,}(?!\d*[-\u2011])');
  static String _accord(String numeros, String une, String plusieurs) =>
      _finDeNumero.allMatches(numeros).length > 1 ? plusieurs : une;
  static String _haut(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  static const _pluriel = {
    'La': 'Les',
    'la': 'les',
    'Cette': 'Ces',
    'cette': 'ces',
  };

  /// Dans l'ordre : chaque tournure, et ce qu'elle devient.
  static final _failles = <(RegExp, String Function(Match))>[
    (_re(r'\s*\(([^()]*CVE[^()]*)\)'), _parenthese),
    // « La faille porte le numéro CVE-… . » : rien à en dire.
    (
      _re(
        '(?:La faille|Elle|Il|Cette faille|Ce défaut) (?:porte|a reçu|a) '
        '(?:le numéro|la référence|pour référence|pour numéro) '
        '$_cve\\s*[.!]\\s*',
      ),
      (_) => '',
    ),
    (
      _re(
        '^(?:Failles?(?: $_m+)?|Références?|Numéros?)\\s*:\\s*'
        '$_cve\\s*(?:[.;]|\$)',
      ),
      (_) => '',
    ),
    (_re('^$_cve\\s*:\\s*($_m)'), (m) => m[1]!.toUpperCase()),
    // « CVE-…, une faille critique, touche » : l'explication suffit, et le
    // verbe la suit sans virgule.
    (
      _re(
        '(^|[.!?…]\\s+)(?:La )?$_cve\\s*,\\s*(une? $_nature[^,.;:!?()]*)'
        '(,\\s+(?!$_suite))?',
      ),
      (m) => '${m[1]}${_haut(m[2]!)}${m[3] == null ? '' : ' '}',
    ),
    (_re('(?:$_debut[Ll]a )?$_cve\\s*,\\s*(?=une? $_nature)'), (_) => ''),
    (_re(',\\s*(?:la )?$_cve\\s*(\\([^()]*\\))\\s*,?\\s*'), (m) => ' ${m[1]} '),
    (
      _re('(?<=[.!?] )(?:Références?|Numéros?)\\s*:\\s*$_cve\\s*[.;]\\s*'),
      (_) => '',
    ),
    (
      _re(
        '(^|[.!?] )(?:Références?|Numéros?)\\s*:\\s*$_cve\\s*(?:,\\s*($_m))?',
      ),
      (m) => '${m[1]}${(m[2] ?? '').toUpperCase()}',
    ),
    (_re('^(Failles?(?: $_m+)?)\\s*:\\s*$_cve\\s*,\\s*'), (m) => '${m[1]} '),
    (_re('\\s*·\\s*$_cve'), (_) => ''),
    // « , numérotée CVE-…, corrigée hier », puis sans suite.
    (_re('$_reference\\s*,\\s*(?=$_suite)'), (_) => ', '),
    (
      _re('$_reference(?:\\s*,)?'),
      (m) => m[0]!.endsWith(',') && !m[0]!.startsWith(',') ? ',' : '',
    ),
    // « MobileBackup, CVE-…, WebKit, CVE-… » : la virgule sépare les noms.
    (
      _re(
        '$_apresMot\\s*,\\s*(?:la )?$_cve\\s*,\\s*'
        '(?=$_suite|[\\x01\\x04]?\\s*\\p{Lu}|'
        '[^,.;:!?()]{2,45},\\s*(?:la )?$_numero)',
      ),
      (_) => ', ',
    ),
    (_re('$_apresMot\\s*,\\s*(?:la )?$_cve\\s*,\\s*'), (_) => ' '),
    (_re('$_apresMot\\s*,\\s*(?:la )?$_cve(?=\\s*[.;:!?)]|\$)'), (_) => ''),
    // « la faille CVE-… », « le bulletin Apple CVE-… »
    (
      _re(
        '$_debut((?:faille|vulnérabilité|bug|défaut|bulletin|alerte|zero-day)s?'
        '(?: [\\p{L}\\p{N}_’-]+(?:\\.$_m+)?)?) $_cve',
        casse: false,
      ),
      (m) => m[1]!,
    ),
    (
      _re('$_debut([Ll]a|[Cc]ette) ($_cve)'),
      (m) => _accord(m[2]!, '${m[1]} faille', '${_pluriel[m[1]]} failles'),
    ),
    (_re('$_debut([LlCc]es) $_cve'), (m) => '${m[1]} failles'),
    // « Deux failles exploitées : CVE-… et CVE-… . »
    (
      _re('($_debut[Ff]ailles?$_fin[^.:;!?]*?)\\s*:\\s*$_cve(?=\\s*[.;!?]|\$)'),
      (m) => m[1]!,
    ),
    // Sujet ou complément : un mot prend la place du numéro.
    (
      _re('(^|[.!?…]\\s+)($_cve)'),
      (m) => '${m[1]}${_accord(m[2]!, 'Cette faille', 'Ces failles')}',
    ),
    (_re(_cve), (m) => _accord(m[0]!, 'cette faille', 'ces failles')),
    (_re(r'\s{2,}'), (_) => ' '),
    (_re('\\s+([,.])(?!$_m)'), (m) => m[1]!),
  ];

  static String _sansFaille(String texte) {
    if (!texte.contains('CVE')) return texte;
    return _failles
        .fold(texte, (t, regle) => t.replaceAllMapped(regle.$1, regle.$2))
        .trim();
  }

  static final _annoncee = _re(
    '(?:(?:référence|faille|numéro)s?\\s*:?\\s*)?$_cve',
  );
  static final _vide = _re(r'^[\s\x01\x02]*\x03[\s\x01\x02]*$');

  /// « (note d'Apple, CVE-…) » : la même parenthèse sans numéro, ou rien.
  static String _parenthese(Match m) {
    final parts = [
      for (final p
          in m[1]!
              .replaceAll(_annoncee, '\x03')
              .split(_re(r'\s*[,;](?:\s+|$)')))
        if (!_vide.hasMatch(p)) p.replaceAll(_re(r'\s*\x03\s*'), ' ').trim(),
    ];
    return parts.any(_re(_m).hasMatch) ? ' (${parts.join(', ')})' : '';
  }

  // ---------- les renvois et les images ----------

  static final _finDePhrase = _re(r'(?<=[.!?…])\s+(?=[\x01\x04]?[«\p{Lu}\d])');
  static final _image = _re(
    r'^(?:Chaque image montre|'
    r'(?:La |Les |Cette |L’|Le |Notre )(?:photo|image|illustration|'
    r'capture d’écran|schéma|carte|graphique)s? '
    '(?:ci-dessus|ci-dessous|ci-contre|date du)$_fin|'
    '.{0,80}$_debut(?:se voit|se voient|est visible|sont visibles) (?:bien )?'
    r'(?:sur|dans) (?:l’illustration|l’image|la photo)\s*[.!]?$|'
    r'En haut, .{0,120}(?:en bas|dessous)|(?:À|A) (?:gauche|droite), )',
    casse: false,
  );
  static final _volet = _re(
    r'^(?:Volet|Épisode|Partie) \d+ · [^:\x04]*:\s*\x04[^\x05]*\x05\s*'
    r'(?:\([^()]*\))?\s*\.?$',
  );
  static final _versAutreArticle = _re(
    r'^([^\x04\x05]{2,60}?)\s*\x04[^\x05]*\x05\s*[.!?…]*$',
  );
  static final _suiteAilleurs = _re(
    '(?:détail|suite|tout|point)$_fin.{0,25}$_debut(?:dans|sur|ici)\$',
    casse: false,
  );
  static final _commeSurLImage = _re(
    ',? comme sur [^,.;:]*${_debut}l’illustration(?: de cet article)?',
  );

  /// « On en a parlé : le bric-à-brac du 24 décembre. »
  static bool _renvoi(String phrase) {
    final m = _versAutreArticle.firstMatch(phrase.trim());
    return m != null && (m[1]!.endsWith(':') || _suiteAilleurs.hasMatch(m[1]!));
  }

  /// Le paragraphe sans ses phrases de renvoi ni ses commentaires d'image.
  static String _alleger(String texte) {
    if (_volet.hasMatch(texte)) return '';
    final phrases = texte.split(_finDePhrase);
    final gardees = phrases.where(
      (p) => !_renvoi(p) && !_image.hasMatch(p.replaceAll(_bornes, '')),
    );
    return (gardees.length == phrases.length ? texte : gardees.join(' '))
        .replaceAll(_commeSurLImage, '');
  }

  // ---------- les chemins de menus ----------

  static final _chevron = _re(r'\s+[>›→]\s+(?:puis )?');
  static const _etape =
      r'(?:« ?)?'
      '(?!(?:Si|Et|Ou|Le|La|Les|Un|Une|Vous|Il|Elle|On)$_fin)'
      r'[A-ZÉÈÀÊÎÔ][^,.;:!?()«»]{0,45}(?: ?»)?';

  /// Deux étapes au moins après le menu de départ : « Dans les Réglages, Apple
  /// ajoute un bouton » n'est pas un chemin.
  static final _menu = _re(
    '$_debut(?:Réglages(?: Système)?|Paramètres|Settings|Préférences|Fichier|'
    'Options avancées|Menu(?=, Paramètres))'
    '(?: (?:de|du|des|et|utilisateur)$_fin[^,.;:!?()«»]{0,30})?(?: ?»)?'
    '(?:, (?:puis )?$_etape){2,}',
  );
  static final _virgule = _re(', (?!puis )(?=$_etape)');

  /// « Réglages > Général > Mise à jour » : une étape après l'autre.
  static String _chemins(String texte) => texte
      .replaceAllMapped(_menu, (m) => m[0]!.replaceAll(_virgule, ', puis '))
      .replaceAll(_chevron, ', puis ');

  // ---------- autour d'un tableau ou d'un encadré ----------

  /// La place d'un tableau, puis celle d'un encadré : rien n'en est dit, mais
  /// la phrase qui les annonçait n'a plus de sens sans eux.
  static const tableau = '\x0eT', encadre = '\x0eE';

  static const _noms =
      '(?:chiffres?|prix|scores?|horaires?|tarifs?|mesures?|relevés?|'
      'calendrier|extraits?|bilan|résultats?|durées?|parts?|montants?|données|'
      'conditions|chances|gestes|valeurs?|dates?)';
  static final _annonceTableau = _re(
    '^(?:Voici|Voilà)$_fin|$_debut(?:le|ce|un|petit) tableau$_fin|'
    '${_debut}ci-dessous$_fin|${_debut}modèle par modèle$_fin',
    casse: false,
  );
  static final _commenteTableau = _re(
    '^(?:(?:Ce|Le) tableau|Cette liste|La liste)$_fin|'
    '^$_noms$_fin(?=[^.]*$_debut(?:(?:(?:tir|calcul|relev|affich|annonc|publi|'
    'consult)ée?s?|arrondie?s?|reprise?s?|selon|d’après|TTC|TVA)$_fin|'
    r'au \d|du \d))'
    '(?!.*$_debut(?:est|sont|a|ont|reste|restent)$_fin)|'
    r'^D’après [^.]{3,80}, consultée?s? le [^.]*\.$',
    casse: false,
  );
  static final _versEncadre = _re(
    '$_debut(?:dans|voir|lire|ouvrez|dépliez) '
    '(?:l’|les |des |un |cet |ces )encadrés?$_fin',
    casse: false,
  );
  static final _deuxPoints = _re(r'\s*:$');

  /// Les blocs à dire : sans les tableaux et les encadrés, ni ce qui les
  /// annonçait ou les commentait, ni les intertitres qui n'ont plus rien sous
  /// eux.
  static List<String> autour(List<Bloc> blocs) {
    final b = [
      for (final x in blocs)
        if (_versEncadre.hasMatch(x.texte))
          x.avec(
            x.texte
                .split(_finDePhrase)
                .where((p) => p.length >= 130 || !_versEncadre.hasMatch(p))
                .join(' '),
          )
        else
          x,
    ]..removeWhere((x) => x.texte.isEmpty);

    for (var i = 0; i < b.length; i++) {
      if (!b[i].saute) continue;
      final avant = b.lastIndexWhere((x) => !x.saute, i);
      if (avant >= 0 && b[avant].niveau == 0 && b[avant].texte.isNotEmpty) {
        final texte = b[avant].texte;
        final phrases = texte.split(_finDePhrase);
        final fin = phrases.last;
        if (b[i].texte == encadre) {
          b[avant] = b[avant].avec(texte.replaceFirst(_deuxPoints, '.'));
        } else if (fin.endsWith(':') ||
            fin.length < 170 && _annonceTableau.hasMatch(fin)) {
          b[avant] = b[avant].avec((phrases..removeLast()).join(' '));
        }
      }
      final apres = b.indexWhere((x) => !x.saute, i);
      if (b[i].texte == tableau && apres >= 0 && b[apres].paragraphe) {
        b[apres] = b[apres].avec(
          b[apres].texte
              .split(_finDePhrase)
              .skipWhile(_commenteTableau.hasMatch)
              .join(' '),
        );
      }
    }
    b.removeWhere((x) => x.texte.isEmpty);

    return [
      for (final (i, x) in b.indexed)
        if (!x.saute && !_resteVide(b, i)) x.texte,
    ];
  }

  /// Un intertitre dont tout le contenu a sauté.
  static bool _resteVide(List<Bloc> b, int i) {
    if (b[i].niveau == 0 || i + 1 == b.length || !b[i + 1].saute) return false;
    final suivant = b.indexWhere((x) => !x.saute, i + 1);
    return suivant < 0 ||
        b[suivant].niveau > 0 && b[suivant].niveau <= b[i].niveau;
  }
}

/// Un paragraphe, une puce ou un intertitre ([niveau] 2 à 4, sinon 0).
class Bloc {
  const Bloc(this.texte, {this.niveau = 0, this.puce = false});

  final String texte;
  final int niveau;
  final bool puce;

  bool get paragraphe => niveau == 0 && !puce;
  bool get saute => texte == TexteDit.tableau || texte == TexteDit.encadre;

  Bloc avec(String texte) => Bloc(texte, niveau: niveau, puce: puce);
}
