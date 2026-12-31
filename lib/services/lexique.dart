import 'dart:convert';

import 'package:flutter/services.dart';

/// Un mot expliqué par la rédaction : deux phrases, parfois un exemple.
class Mot {
  Mot({
    required this.mot,
    required this.sens,
    this.exemple = '',
    this.formes = const [],
  });

  final String mot;
  final String sens;
  final String exemple;

  /// Pluriels et synonymes reconnus dans les articles.
  final List<String> formes;

  factory Mot.fromJson(Map<String, dynamic> j) => Mot(
    mot: j['mot'] as String,
    sens: j['sens'] as String,
    exemple: j['exemple'] as String? ?? '',
    formes: (j['formes'] as List? ?? const []).cast<String>(),
  );
}

/// Le lexique du journal, embarqué dans l'app : il s'ouvre sans réseau.
class Lexique {
  Lexique(this.mots) {
    for (final m in mots) {
      for (final f in [m.mot, ...m.formes]) {
        _parForme[_normal(f)] = m;
      }
    }
    // Les expressions longues d'abord : « clé publique » avant « clé ».
    final formes = _parForme.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    _motif = formes.isEmpty
        ? null
        : RegExp(
            '(?<![\\p{L}\\p{N}-])(${formes.map(_souple).join('|')})'
            '(?![\\p{L}\\p{N}-])',
            caseSensitive: false,
            unicode: true,
          );
  }

  static final vide = Lexique(const []);

  static Future<Lexique> charger([AssetBundle? bundle]) async {
    final texte = await (bundle ?? rootBundle).loadString(
      'assets/donnees/lexique.json',
    );
    return Lexique([
      for (final j in jsonDecode(texte) as List)
        Mot.fromJson((j as Map).cast<String, dynamic>()),
    ]);
  }

  final List<Mot> mots;
  final _parForme = <String, Mot>{};
  late final RegExp? _motif;

  /// Pas plus que ça par article : au-delà, le texte devient un sapin de Noël.
  static const maxParArticle = 7;

  Mot? chercher(String forme) => _parForme[_normal(forme)];

  /// Souligne la première apparition de chaque mot connu, dans les
  /// paragraphes et les listes. Ni titres, ni liens, ni sources.
  String souligner(String html) {
    final motif = _motif;
    if (motif == null) return html;
    final vus = <Mot>{};
    final sortie = StringBuffer();
    // Profondeur des balises où l'on ne souligne rien.
    var interdit = 0;
    var dansTexte = 0;
    var i = 0;
    for (final balise in _balise.allMatches(html)) {
      final texte = html.substring(i, balise.start);
      sortie.write(
        interdit == 0 && dansTexte > 0
            ? _soulignerTexte(texte, motif, vus)
            : texte,
      );
      sortie.write(balise.group(0));
      i = balise.end;
      final nom = balise.group(2)!.toLowerCase();
      final ferme = balise.group(1) == '/';
      if (balise.group(0)!.endsWith('/>')) continue;
      if (_sansMots.contains(nom)) {
        interdit = (interdit + (ferme ? -1 : 1)).clamp(0, 99);
      } else if (nom == 'p' || nom == 'li') {
        dansTexte = (dansTexte + (ferme ? -1 : 1)).clamp(0, 99);
      }
    }
    sortie.write(html.substring(i));
    return sortie.toString();
  }

  String _soulignerTexte(String texte, RegExp motif, Set<Mot> vus) {
    if (vus.length >= maxParArticle || texte.trim().isEmpty) return texte;
    return texte.replaceAllMapped(motif, (m) {
      final trouve = m.group(0)!;
      final mot = chercher(trouve);
      if (mot == null || vus.length >= maxParArticle || !vus.add(mot)) {
        return trouve;
      }
      return '<a class="mot" href="mot:${Uri.encodeComponent(mot.mot)}">'
          '$trouve</a>';
    });
  }

  static final _balise = RegExp(r'<(/?)([a-zA-Z][a-zA-Z0-9]*)[^>]*>');
  static const _sansMots = {
    'a',
    'h1',
    'h2',
    'h3',
    'h4',
    'em',
    'figcaption',
    'table',
    'script',
    'style',
    'code',
    'pre',
    'blockquote',
  };

  /// Les apostrophes arrivent en `’`, en `'` ou en entité HTML.
  static String _normal(String s) => s
      .toLowerCase()
      .replaceAll('&rsquo;', '’')
      .replaceAll('&#8217;', '’')
      .replaceAll("'", '’')
      .replaceAll(RegExp(r'\s+'), ' ');

  static String _souple(String forme) =>
      RegExp.escape(forme)
          .replaceAll('’', "(?:’|'|&rsquo;|&#8217;)")
          .replaceAll(' ', r'\s+');
}
