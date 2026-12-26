import '../util/html_text.dart';

/// L'édition lue : Estelle ouvre, enchaîne les sujets et conclut.
///
/// La rédaction dépose un seul fichier par jour, avec l'accueil, une transition
/// par sujet et la fin. Sa description dit où commence chacun et dans quel
/// ordre passent les articles ; entre deux transitions, l'app joue la lecture
/// de l'article déjà en ligne. Une lecture refaite après un EDIT s'entend donc
/// aussi dans l'édition.
class EditionLue {
  const EditionLue({
    required this.jour,
    required this.accueil,
    required this.sujets,
    required this.fin,
  });

  /// Le jour de l'édition, à minuit.
  final DateTime jour;

  /// L'ouverture, avec le sommaire.
  final String accueil;

  /// Les articles, les plus importants d'abord, et leur transition.
  final List<({int article, String transition})> sujets;

  final String fin;

  /// Deux éditions du même jour sont la même : l'écoute reprend où elle était.
  String get cle =>
      '${jour.year}-${'${jour.month}'.padLeft(2, '0')}-'
      '${'${jour.day}'.padLeft(2, '0')}';

  String? transition(int article) =>
      sujets.where((s) => s.article == article).firstOrNull?.transition;

  /// « Édition lue : 2026-12-26. accueil 0.50-42.84, 4982 43.84-54.62, … »
  static final _entete = RegExp(r'Édition lue\s*:\s*(\d{4}-\d{2}-\d{2})\.');
  static final _extrait = RegExp(
    r'\b(accueil|fin|\d+) (\d+\.\d+)[-\u2013](\d+\.\d+)',
  );

  static EditionLue? fromWp(Map<String, dynamic> json) {
    final url = json['source_url'];
    final description = json['description'];
    if (url is! String || !url.startsWith('https://')) return null;
    final texte = htmlToPlainText(
      description is Map ? '${description['rendered']}' : '',
    ).replaceAll('\u00a0', ' ');
    final entete = _entete.firstMatch(texte);
    if (entete == null) return null;
    String? accueil, fin;
    final sujets = <({int article, String transition})>[];
    for (final m in _extrait.allMatches(texte, entete.end)) {
      final son = extrait(url, m.group(2)!, m.group(3)!);
      switch (m.group(1)!) {
        case 'accueil':
          accueil = son;
        case 'fin':
          fin = son;
        case final numero:
          sujets.add((article: int.parse(numero), transition: son));
      }
    }
    if (accueil == null || fin == null || sujets.isEmpty) return null;
    return EditionLue(
      jour: DateTime.parse(entete.group(1)!),
      accueil: accueil,
      sujets: sujets,
      fin: fin,
    );
  }

  /// Un morceau d'un fichier s'écrit comme sur le web : `…m4a#t=43.84,54.62`.
  static String extrait(String url, String debut, String fin) =>
      '$url#t=$debut,$fin';

  /// L'adresse, le début et la fin d'un extrait ; null pour un fichier entier.
  static ({String url, Duration debut, Duration fin})? lireExtrait(
    String chemin,
  ) {
    final m = RegExp(r'^(.+)#t=([\d.]+),([\d.]+)$').firstMatch(chemin);
    if (m == null) return null;
    Duration temps(int g) =>
        Duration(milliseconds: (double.parse(m.group(g)!) * 1000).round());
    return (url: m.group(1)!, debut: temps(2), fin: temps(3));
  }
}
