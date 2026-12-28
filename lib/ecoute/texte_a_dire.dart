import '../models/article.dart';
import '../util/dates.dart';
import '../util/html_text.dart';
import 'code_a_dire.dart';
import 'respiration.dart';

/// Prépare un article pour la voix : on dit ce qu'un présentateur dirait.
///
/// Les sources, les légendes, les renvois, les encadrés repliés et « En bref »
/// sautent, un tableau se résume au lieu d'être récité, une commande reste à
/// lire, et les sigles qui coincent passent par un petit lexique de
/// prononciation. Mêmes choix que pour Julie, sur le Mac.
class TexteADire {
  const TexteADire({this.prononciation = const {}});

  /// Ce qui est écrit → ce qu'il faut dire (`assets/donnees/prononciation.json`).
  /// C'est la liste de la voix du téléphone ; Julie a la sienne, sur le Mac.
  final Map<String, String> prononciation;

  /// Longueur visée d'un morceau : assez court pour démarrer vite, assez long
  /// pour garder l'intonation d'un paragraphe.
  static const maxMorceau = 420;

  List<String> morceaux(Article a) {
    final corps = _paragraphes(a.contentHtml);
    final textes = [
      '${a.title}.',
      // Le chapô donne envie de lire ; qui écoute a déjà choisi. Celui du
      // bric-à-brac sert de sommaire.
      if (a.excerpt.isNotEmpty &&
          (corps.isEmpty || a.title.toLowerCase().contains('bric-à-brac')))
        a.excerpt,
      ...corps,
    ];
    return [
      for (final t in textes)
        for (final m in _couper(dire(t)))
          if (m.isNotEmpty) m,
    ];
  }

  static bool _soir(DateTime d) => d.hour >= 18 || d.hour < 5;

  /// Les mêmes phrases de liaison, dites par la voix du journal.
  static String liaisonAccueil(DateTime maintenant) =>
      _soir(maintenant) ? _bonsoir : _bonjour;
  static const liaisonFin = 'assets/voix/julie-fin.m4a';
  static const liaisons = [_bonjour, _bonsoir, liaisonFin];

  static const _bonjour = 'assets/voix/julie-bonjour.m4a';
  static const _bonsoir = 'assets/voix/julie-bonsoir.m4a';

  /// Phrase d'accueil d'une écoute de plusieurs articles.
  static String accueil(int nombre, DateTime maintenant) {
    final bonjour = _soir(maintenant) ? 'Bonsoir' : 'Bonjour';
    final articles = nombre == 1 ? 'un article' : '$nombre articles';
    return '$bonjour. Voici votre pause du ${jourMois(maintenant)}, '
        '$articles.';
  }

  static const fin = 'Et puis c’est fini. Bonne fin de pause !';

  List<String> _paragraphes(String html) {
    final sortie = <String>[];
    var reste = html
        .replaceAll(
          RegExp(
            r'<(script|style|iframe)\b[^>]*>.*?</\1>',
            dotAll: true,
            caseSensitive: false,
          ),
          '',
        )
        // Repliés à l'écran, ils le restent à l'oreille.
        .replaceAll(RegExp(r'<details\b.*?</details>', dotAll: true), '')
        .replaceAllMapped(_tableau, (m) => _resumer(m[1]))
        .replaceAll(RegExp('<!--.*?-->', dotAll: true), '')
        // Images, vidéos et messages intégrés, légendes comprises.
        .replaceAll(RegExp(r'<figure.*?</figure>', dotAll: true), '');
    reste = CodeADire.remplacer(reste);
    // Les sources se lisent, elles ne s'écoutent pas.
    reste = reste.replaceAll(
      RegExp(
        r'<p[^>]*>\s*(?:<(?:em|i|strong)>\s*)*Sources?\s*:.*?</p>',
        dotAll: true,
      ),
      '',
    );
    // « En bref » redit l'article en trois puces : utile à l'œil, pas à
    // l'oreille. On saute jusqu'à l'intertitre suivant, ou jusqu'au bout.
    reste = reste.replaceAll(_enBref, '');
    // Un paragraphe qui n'est qu'un lien vers un autre article du journal.
    reste = reste.replaceAll(_renvoi, '');
    // « (note d'Apple, CVE-2026-114015) » : le numéro d'abord, puis le renvoi.
    reste = reste.replaceAllMapped(
      RegExp(r'\s*\([^()]*\)'),
      (m) => _parenthese(m[0]!),
    );
    // « (on en avait parlé : …) », « (aide de Google) » : une parenthèse qui
    // ne contient qu'un lien, avec ou sans formule d'introduction.
    reste = reste.replaceAll(
      RegExp(r'\s*\((?:[^()<]{0,60})?<a\b[^>]*>[^<]*</a>[^()<]{0,8}\)'),
      '',
    );
    for (final p in htmlToParagraphs(reste)) {
      final texte = p.contains(_image)
          ? p.split(_finDePhrase).where((x) => !x.contains(_image)).join(' ')
          : p.trim();
      if (texte.isEmpty) continue;
      // Un intertitre ou une puce sans point final : la voix a besoin d'une
      // chute.
      sortie.add(
        RegExp(r'[.!?…:»]$').hasMatch(texte)
            ? texte
            : '${texte.replaceFirst(RegExp(r'\s*[;,]$'), '')}.',
      );
    }
    return sortie;
  }

  static final _enBref = RegExp(
    r'<h([2-4])\b[^>]*>(?:\s|<[^/][^>]*>|[^<\p{L}])*En(?:\s|&nbsp;)+bref'
    r'(?:[^<\p{L}]|</(?!h)[^>]*>)*</h\1>.*?(?=<h[2-4]\b|$)',
    dotAll: true,
    caseSensitive: false,
    unicode: true,
  );

  /// Un tableau, et la phrase que la rédaction a pu lui préparer juste avant :
  /// `<!-- oral: … -->`. Sa légende ne se dit jamais.
  static final _tableau = RegExp(
    r'(?:<!--\s*oral\s*:((?:(?!-->).)*)-->\s*)?'
    r'(?:<figure[^>]*wp-block-table.*?</figure>|<table\b.*?</table>)',
    dotAll: true,
  );

  static String _resumer(String? oral) => oral == null || oral.trim().isEmpty
      ? '<p>Un tableau complète ce passage, à voir dans l’article.</p>'
      : '<p>${oral.trim()}</p><p>Le tableau complet est dans l’article.</p>';

  static final _renvoi = RegExp(
    r'<p\b[^>]*>(?:\s|<(?:em|strong)>)*[^<]{0,60}'
    r'<a\b[^>]*href="https://lebienheureux\.be/[^>]*>[^<]*</a>'
    r'(?:\s|[.…]|</(?:em|strong)>)*</p>',
  );

  /// Une phrase qui commente une image que l'oreille n'a pas.
  static final _image = RegExp(
    r'(?:^|[.!?…]\s+)Chaque (?:image|photo|capture|schéma) montre\b|'
    r'\b(?:image|photo|capture|schéma|graphique|vidéo|carte)s?\b[^.!?…]*'
    r'\bci-(?:dessous|dessus|contre)\b',
    caseSensitive: false,
  );

  static const _cve = r'CVE[-\u2011]\d{4}[-\u2011]\d+';
  static const _cves = '$_cve(?:(?:\\s*,|\\s+et|\\s+ou)\\s+$_cve)*';

  /// La même parenthèse sans numéro de faille, ou rien s'il ne reste rien.
  static String _parenthese(String brut) {
    if (!brut.contains(RegExp(_cve))) return brut;
    final reste = brut
        .trim()
        .replaceAll(RegExp('(?:[,;:]|\\bet\\b|\\bou\\b)?\\s*$_cves'), '')
        .replaceFirst(RegExp(r'^\(\s*(?:[,;:]|et\b|ou\b)?\s*'), '(')
        .replaceFirst(RegExp(r'\s*[,;:]?\s*\)$'), ')');
    return reste == '()' ? '' : ' $reste';
  }

  static const _nomDeFaille =
      r'\b(?:faille|vulnérabilité|brèche|bug|défaut)s?'
      r'(?:\s+(?!(?:est|sont|était|et|ou|de|à)\b)\p{Ll}+)?';

  /// « , suivie sous le numéro CVE-… », « , numérotée CVE-… », « , CVE-…, »
  static const _apposition =
      r'(?:,?\s+(?:(?:[\p{L}-]+ée?s?|suivie?s?|connue?s?)\s+)?'
      r'(?:sous|comme)\s+(?:(?:le|la|les)\s+)?'
      r'(?:l’)?(?:(?:numéro|nom|code|référence|identifiant)s?\s+)?'
      r'|,?\s+(?:numérot|référenc|répertori|catalogu)ée?s?\s+'
      '|(?<!$_cve)\\s*[,:]\\s*(?=$_cves\\s*(?:[,;.:)]|\$)))$_cves'
      r'(?:,(?=\s+\p{Ll}))?';

  static final _finDePhraseAvant = RegExp(r'(?:^|[.!?…]\s+)$');

  /// Un numéro de faille se copie, il ne s'écoute pas : « la faille
  /// CVE-2026-58882 plante » devient « la faille plante ».
  static String sansNumeroDeFaille(String texte) {
    if (!texte.contains(RegExp(_cve))) return texte;
    return texte
        .replaceAllMapped(RegExp(r'\s*\([^()]*\)'), (m) => _parenthese(m[0]!))
        .replaceAllMapped(
          RegExp('($_nomDeFaille)\\s+$_cves', unicode: true),
          (m) => m[1]!,
        )
        .replaceAll(RegExp(_apposition, unicode: true), '')
        // Sujet ou complément : le mot prend la place du numéro.
        .replaceAllMapped(
          RegExp('(?:\\b(la|le|les|de|à)\\s+)?($_cves)', caseSensitive: false),
          (m) {
            final un = RegExp(_cve).allMatches(m[2]!).length == 1;
            final dit = switch (m[1]?.toLowerCase()) {
              'de' => un ? 'de la faille' : 'des failles',
              'à' => un ? 'à la faille' : 'aux failles',
              _ => un ? 'la faille' : 'les failles',
            };
            return _finDePhraseAvant.hasMatch(m.input.substring(0, m.start))
                ? '${dit[0].toUpperCase()}${dit.substring(1)}'
                : dit;
          },
        );
  }

  /// Le même texte, tel qu'il se prononce.
  String dire(String texte) {
    var t = CodeADire.adresses(sansNumeroDeFaille(texte))
        .replaceAll(RegExp('[\u00a0\u202f]'), ' ')
        .replaceAll(_emoji, '')
        // suspect@safeonweb.be : l'arobase se détache.
        .replaceAllMapped(
          RegExp(r'\b([\w.+-]+)@(?=[\w-]+\.)'),
          (m) =>
              '${m[1]!.replaceAll('.', ' point ').replaceAll('+', ' plus ')}'
              ', arobase, ',
        )
        .replaceAllMapped(
          // 078 170 170 : un numéro se dicte par groupes.
          RegExp(r'\b0(\d{2,3})[ /.](\d{2,3})[ .](\d{2,3})(?:[ .](\d{2}))?\b'),
          (m) => [
            '0${m.group(1)}',
            m.group(2)!,
            m.group(3)!,
            ?m.group(4),
          ].map((g) => g.split('').join(' ')).join(', '),
        )
        // Réglages > Général > Mise à jour : une étape après l'autre.
        .replaceAll(_chevron, ', puis ')
        .replaceAllMapped(
          _menu,
          (m) => m[0]!.replaceAll(RegExp(r', (?!puis\b)'), ', puis '),
        )
        // 12.4.3-4052 : la version, une pause, puis le numéro de fabrication.
        .replaceAllMapped(
          RegExp(r'(\d+(?:\.\d+)+)[-\u2011](?=\d+\b)'),
          (m) => '${m.group(1)}, ',
        )
        // « GPT-6.3 Astra » : une pause entre la version et le nom.
        .replaceAllMapped(_versionPuisNom, (m) => '${m.group(1)}, ')
        .replaceAllMapped(
          // 27.3.1 : des points qui se disent.
          RegExp(r'\b(\d+)\.(\d+)(?:\.(\d+))?(?:\.(\d+))?\b'),
          (m) => [
            m.group(1)!,
            m.group(2)!,
            ?m.group(3),
            ?m.group(4),
          ].join(' point '),
        )
        .replaceAllMapped(
          // 19 h 30, 21h
          RegExp(r'\b(\d{1,2})\s?h(?:\s?(\d{2}))?\b'),
          (m) => m.group(2) == null
              ? '${m.group(1)} heures'
              : '${m.group(1)} heures ${m.group(2)}',
        )
        // 292 000 se lit d'une traite.
        .replaceAllMapped(RegExp(r'(\d) (?=\d{3}\b)'), (m) => m.group(1)!)
        .replaceAllMapped(RegExp(r'(\d)\s?€'), (m) => '${m.group(1)} euros')
        .replaceAllMapped(RegExp(r'(\d)\s?%'), (m) => '${m.group(1)} pour cent')
        .replaceAll(RegExp(r'\bn°\s?'), 'numéro ')
        .replaceAll('≈', 'environ ');
    for (final (motif, dit) in _regles[prononciation] ??= _ordonner()) {
      t = t.replaceAll(motif, dit);
    }
    t = t.replaceAllMapped(_unite, (m) {
      final nom = _unites[m[3]]!;
      final entier = int.tryParse(m[2]!.split(',').first) ?? 2;
      return m[1] == null && entier < 2
          ? '${m[2]} ${nom.replaceFirst('s', '').replaceFirst('és', 'é')}'
          : '${m[1] ?? ''}${m[2]} $nom';
    });
    return Respiration.respirer(t.replaceAll(RegExp(r'\s+'), ' ').trim());
  }

  /// L'expression la plus longue d'abord, quel que soit l'ordre du fichier.
  List<(RegExp, String)> _ordonner() {
    final mots = {..._liaisons, ...prononciation};
    return [
      for (final ecrit
          in mots.keys.toList()..sort((a, b) => b.length.compareTo(a.length)))
        (
          RegExp(
            // « .be » se lit au bout d'un nom ; le reste, en mot entier.
            '(?<${ecrit.startsWith('.') ? '=' : '!'}[\\p{L}\\p{N}_])'
            '${RegExp.escape(ecrit)}(?![\\p{L}\\p{N}_])',
            unicode: true,
          ),
          mots[ecrit]!,
        ),
    ];
  }

  static final _regles = Expando<List<(RegExp, String)>>();

  /// Ce qui se dit autrement partout : le script du Mac a ses propres règles
  /// pour ces mots-là, ils restent donc hors du lexique commun.
  static const _liaisons = {
    '.be': ' point bé eux',
    '.eu': ' point eux u',
    '.fr': ' point effe erre',
    'EDIT': 'Correction',
    'etc.': 'et cetera',
  };

  /// Après un nombre seulement : « Microsoft To Do » n'est pas un téraoctet.
  static const _unites = {
    'Go': 'gigaoctets',
    'GB': 'gigaoctets',
    'Mo': 'mégaoctets',
    'To': 'téraoctets',
    'Gb/s': 'gigabits par seconde',
    'Gbit/s': 'gigabits par seconde',
    'Mbit/s': 'mégabits par seconde',
    'Mbps': 'mégabits par seconde',
    'Mb/s': 'mégabits par seconde',
    'kbps': 'kilobits par seconde',
    'km/h': 'kilomètres heure',
    'km²': 'kilomètres carrés',
    'cm²': 'centimètres carrés',
    'mm²': 'millimètres carrés',
    'm²': 'mètres carrés',
    'km': 'kilomètres',
    'mm': 'millimètres',
    'MHz': 'mégahertz',
    'GHz': 'gigahertz',
  };
  static final _unite = RegExp(
    r'(point )?(?<![\d,])(\d+(?:,\d+)?) ?'
    '(${(_unites.keys.toList()..sort((a, b) => b.length.compareTo(a.length))).join('|')})'
    r'(?![\p{L}\p{N}_/²])',
    unicode: true,
  );

  /// Coupe un long paragraphe aux fins de phrase.
  static List<String> _couper(String texte) {
    if (texte.length <= maxMorceau) return [texte];
    final phrases = texte.split(_finDePhrase);
    final morceaux = <String>[];
    var courant = '';
    for (final p in phrases) {
      if (courant.isNotEmpty && courant.length + p.length > maxMorceau) {
        morceaux.add(courant);
        courant = p;
      } else {
        courant = courant.isEmpty ? p : '$courant $p';
      }
    }
    if (courant.isNotEmpty) morceaux.add(courant);
    return morceaux;
  }

  static final _finDePhrase = RegExp(
    r'(?<=[.!?…])\s+(?=[\p{Lu}«\d])',
    unicode: true,
  );

  static final _chevron = RegExp(
    r'(?<=[\p{L}\d»)]) ?[>›→] ?(?=[\p{L}\d«])',
    unicode: true,
  );

  /// « Réglages, Général, Mise à jour logicielle » : deux étapes au moins après
  /// la première, sinon la virgule peut être celle de la phrase.
  static final _menu = RegExp(
    r'\b(?:Réglages|Paramètres|Préférences)'
    r'(?:, (?:puis )?\p{Lu}[\p{L}\d’ -]{1,40}){2,6}(?=[.,;:)]|$)',
    unicode: true,
  );

  static final _versionPuisNom = RegExp(
    r'(\d\.\d+) (?!(?:[KMGT]o|[MG]b(?:ps)?)\b)(?=\p{Lu}\p{Ll})',
    unicode: true,
  );

  static final _emoji = RegExp(
    r'[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0F}\u{200D}\u{2B00}-\u{2BFF}]',
    unicode: true,
  );
}
