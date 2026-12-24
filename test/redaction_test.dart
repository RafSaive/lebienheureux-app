import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Les règles d'écriture du journal valent aussi pour les textes de l'app.
void main() {
  /// Les chaînes d'un fichier, sans les commentaires ni les expressions
  /// régulières.
  Iterable<(String, String)> textes() sync* {
    final fichiers = [
      for (final d in ['lib', 'assets/donnees', 'android/app/src/main/res'])
        ...Directory(d).listSync(recursive: true).whereType<File>(),
      ...Directory('ios')
          .listSync(recursive: true)
          .whereType<File>()
          .where(
            (f) =>
                RegExp(r'ios/(Runner|UneWidget|PartagerLabo|Commun)/')
                    .hasMatch(f.path),
          ),
    ];
    for (final f in fichiers) {
      if (!RegExp(r'\.(dart|json|xml|swift|plist)$').hasMatch(f.path)) continue;
      for (final (i, ligne) in f.readAsLinesSync().indexed) {
        if (ligne.trimLeft().startsWith('//')) continue;
        yield ('${f.path}:${i + 1}', ligne);
      }
    }
  }

  void aucun(RegExp motif, String regle) {
    final fautes = [
      for (final (ou, ligne) in textes())
        if (motif.hasMatch(ligne)) '$ou ${ligne.trim()}',
    ];
    expect(fautes, isEmpty, reason: regle);
  }

  test('aucun tiret cadratin', () {
    // Sauf dans la table qui décode les entités HTML du site.
    aucun(RegExp('^(?!.*mdash).*—'), 'tiret cadratin');
  });

  test('« e-mail », et rien d’autre', () {
    aucun(RegExp(r'\b(courriel|mél)s?\b', caseSensitive: false), 'e-mail');
  });

  test('l’app ne parle jamais d’abonnement au journal', () {
    // Le chemin de la page du site n'est pas un texte.
    aucun(RegExp(r'(?<!/)\babonn', caseSensitive: false), 'abonnement');
  });

  test('une espace insécable avant ? ! : ; et dans les guillemets', () {
    final chaine = RegExp(r"'(?:[^'\\]|\\.)*'");
    final code = RegExp(r"RegExp|\br'|debugPrint|\? '|'« '|^\s*import ");
    final coupable = RegExp(r'[\p{L}\d’»)}…] [?!:;»]|« ', unicode: true);
    final fautes = [
      for (final (ou, ligne) in textes())
        // Le texte dit par la voix passe à la ligne où il veut.
        if (ou.startsWith('lib/') &&
            !ou.contains('texte_a_dire') &&
            !code.hasMatch(ligne))
          for (final m in chaine.allMatches(ligne))
            if (coupable.hasMatch(m.group(0)!)) '$ou ${m.group(0)}',
    ];
    expect(fautes, isEmpty);
  });
}
