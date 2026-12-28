import '../models/article.dart';
import '../util/dates.dart';
import '../util/html_text.dart';
import 'code_a_dire.dart';
import 'respiration.dart';
import 'texte_dit.dart';

/// Prépare un article pour la voix : on dit ce qu'un présentateur dirait.
///
/// Les sources, les légendes, les renvois, les tableaux, les encadrés et « En
/// bref » sautent, une commande reste à lire, et les sigles qui coincent
/// passent par un petit lexique de prononciation. Mêmes choix que pour Julie,
/// sur le Mac.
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
      '${TexteDit.phrase(a.title)}.',
      // Le chapô donne envie de lire ; qui écoute a déjà choisi. Celui du
      // bric-à-brac sert de sommaire.
      if (a.excerpt.isNotEmpty && (corps.isEmpty || a.title.contains(_brac)))
        TexteDit.phrase(a.excerpt),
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
    var reste = html
        .replaceAll(RegExp('<!--.*?-->', dotAll: true), '')
        .replaceAll(_tableau, '<p>${TexteDit.tableau}</p>')
        .replaceAllMapped(_legende, (m) => m[1]!)
        .replaceAll(_encadre, '<p>${TexteDit.encadre}</p>')
        .replaceAll(_muet, '')
        // « un fichier <code>.zip</code> » : le point ne se dit pas.
        .replaceAllMapped(_extension, (m) => m[1]!);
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
    reste = TexteDit.borner(reste.replaceAll(_enBref, ''));
    reste = reste
        .replaceAll(_enLigne, '')
        .replaceAllMapped(_genre, (m) => '${m[0]}\x0f${m[1] ?? 0}');
    final blocs = <Bloc>[];
    for (final p in htmlToParagraphs(reste)) {
      // L'intertitre et la puce gardent leur rang jusqu'au tri.
      final marque = p.startsWith('\x0f');
      final rang = marque ? int.parse(p[1]) : 0;
      final texte = TexteDit.phrase(marque ? p.substring(2) : p)
          .replaceFirstMapped(
            _edit,
            (m) =>
                'Mise à jour du ${m[1]!.replaceFirst(':', ' h ')}. '
                '${m[2]!.toUpperCase()}',
          );
      if (texte.isEmpty) continue;
      blocs.add(Bloc(texte, niveau: rang, puce: marque && rang == 0));
    }
    return [
      for (final texte in TexteDit.autour(blocs))
        // Un intertitre ou une puce sans point final : la voix a besoin d'une
        // chute.
        RegExp(r'[.!?…:»]$').hasMatch(texte)
            ? texte
            : '${texte.replaceFirst(RegExp(r'\s*[;,]$'), '')}.',
    ];
  }

  static final _brac = RegExp(
    'bric-à-brac|les brèves du jour',
    caseSensitive: false,
  );

  static final _enBref = RegExp(
    r'<h([2-4])\b[^>]*>(?:\s|<[^/][^>]*>|[^<\p{L}])*'
    r'(?:En(?:\s|&nbsp;)+bref|Sources?)'
    r'(?:[^<\p{L}]|</(?!h)[^>]*>)*</h\1>.*?(?=<h[2-4]\b|$)',
    dotAll: true,
    caseSensitive: false,
    unicode: true,
  );

  /// Ce que l'oreille n'a pas : images et vidéos, légendes comprises, messages
  /// intégrés, boutons.
  static final _muet = RegExp(
    r'<(script|style|iframe|figure|svg|video|audio|button|form)\b'
    r'[^>]*>.*?</\1>|'
    r'<(blockquote|p|div)\b[^>]*\bclass="[^"]*(?<![\w-])'
    r'(?:twitter-tweet|embed-x|lbh-reseaux-article|lbn-apps)(?![\w-])[^>]*>'
    r'.*?</\2>',
    dotAll: true,
    caseSensitive: false,
  );
  static final _extension = RegExp(
    r'<code[^>]*>\s*\.(?!git\b)([a-zA-Z0-9]{2,5})\s*</code>',
  );

  /// Sans ces balises, « <strong>Gmail</strong>, » ne prend pas d'espace.
  static final _enLigne = RegExp(
    r'</?(?:strong|em|b|i|u|s|span|mark|small|sub|sup|abbr|code|kbd|q|cite)\b'
    r'[^>]*>',
    caseSensitive: false,
  );

  /// « EDIT 2 · 22 déc. à 15:42 : correction »
  static final _edit = RegExp(
    r'^EDIT(?: \d+)? · (.{4,30}?\d{1,2}(?::| h )\d{2})\s*[:.]?\s*(.)',
  );

  /// Rien ne se dit d'un tableau ni d'un encadré : trop de chiffres pour
  /// l'oreille.
  static final _tableau = RegExp(
    r'<figure\b[^>]*>\s*(?:<div[^>]*>\s*)?<table\b.*?</table>.*?</figure>|'
    r'<table\b.*?</table>',
    dotAll: true,
    caseSensitive: false,
  );
  static final _encadre = RegExp(
    r'<(details|aside)\b[^>]*>.*?</\1>',
    dotAll: true,
    caseSensitive: false,
  );

  /// Un paragraphe tout en italique juste sous un tableau : sa légende.
  static final _legende = RegExp(
    '(<p>${TexteDit.tableau}</p>\\s*)'
    r'<p\b[^>]*>\s*<(em|i|small)\b[^>]*>(?:(?!</p>).)*</\2>[.\s]*</p>',
    dotAll: true,
    caseSensitive: false,
  );
  static final _genre = RegExp(
    r'<(?:h([2-4])|li)\b[^>]*>',
    caseSensitive: false,
  );

  /// Le même texte, tel qu'il se prononce.
  String dire(String texte) {
    var t = CodeADire.adresses(texte)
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
        // « EDIT 1 · 24 déc. à 18:00 »
        .replaceAllMapped(_mois, (m) => '${m[1]} ${_moisEntiers[m[2]]}')
        .replaceAllMapped(
          // 19 h 30, 21h
          RegExp(r'\b(\d{1,2})\s?h(?:\s?(\d{2}))?\b'),
          (m) => m.group(2) == null || m.group(2) == '00'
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

  static const _moisEntiers = {
    'janv': 'janvier',
    'févr': 'février',
    'avr': 'avril',
    'juil': 'juillet',
    'sept': 'septembre',
    'oct': 'octobre',
    'nov': 'novembre',
    'déc': 'décembre',
  };
  static final _mois = RegExp(
    r'\b(\d{1,2}|1er) ('
    '${_moisEntiers.keys.join('|')}'
    r')\.(?= \p{Ll})',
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
