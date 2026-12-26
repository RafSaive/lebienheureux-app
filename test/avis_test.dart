import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lebienheureux/avis/plan.dart';
import 'package:lebienheureux/models/appareils.dart';
import 'package:lebienheureux/models/article.dart';
import 'package:lebienheureux/models/echeance.dart';
import 'package:lebienheureux/state/reglages.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));
  final midi = DateTime(2026, 12, 24, 12);

  Echeance echeance(String quand, [String titre = 'Faire ses copies']) =>
      Echeance.fromJson({'quand': quand, 'titre': titre})!;

  group('Les échéances', () {
    test('se disent en français', () {
      expect(echeance('2026-12-31').enClair, 'avant le 31 décembre');
      expect(echeance('2027-01-01').enClair, 'avant le 1er janvier');
      expect(echeance('2027-01').enClair, 'en janvier');
      expect(echeance('2027-01-milieu').enClair, 'mi-janvier');
      expect(echeance('2027-01-fin').enClair, 'fin janvier');
      expect(Echeance.fromJson({'quand': 'bientôt', 'titre': 'x'}), isNull);
    });

    test(
      'le rappel vient trois jours avant, ou la veille, ou le jour même',
      () {
        expect(echeance('2026-12-31').rappel(midi), DateTime(2026, 12, 28, 9));
        expect(echeance('2026-12-26').rappel(midi), DateTime(2026, 12, 25, 9));
        expect(echeance('2026-12-24').rappel(midi), isNull);
      },
    );

    test('une date vague court jusqu’au bout du mois', () {
      final e = echeance('2027-01-debut');
      expect(e.passee(DateTime(2027, 1, 31, 23)), isFalse);
      expect(e.passee(DateTime(2027, 2)), isTrue);
    });

    test('celles de l’app sont lisibles et parlent d’appareils connus', () {
      final lues = jsonDecode(
        File('assets/donnees/echeances.json').readAsStringSync(),
      ) as List;
      final connus = {for (final a in appareils) a.id};
      for (final j in lues) {
        final e = Echeance.fromJson((j as Map).cast<String, dynamic>());
        expect(e, isNotNull, reason: '$j');
        expect(e!.geste, isNotEmpty);
        expect(connus, containsAll(e.appareils));
      }
    });
  });

  group('Les notifications prévues', () {
    List<AvisPrevu> plan({
      bool reveil = false,
      bool echeances = false,
      List<Echeance> aRappeler = const [],
    }) => planifier(
      maintenant: midi,
      reveil: reveil,
      echeances: echeances,
      aRappeler: aRappeler,
    );

    test('rien sans l’accord du lecteur', () {
      expect(plan(aRappeler: [echeance('2026-12-31')]), isEmpty);
    });

    test('le Réveil sonne à 7 h, une semaine, puis se tait', () {
      final p = plan(reveil: true);
      expect(p, hasLength(joursDeReveil));
      expect(p.first.quand, DateTime(2026, 12, 25, 7));
      expect({for (final a in p) a.quand.hour}, {7});
    });

    test('jamais deux le même jour, jamais la nuit', () {
      final p = plan(
        reveil: true,
        echeances: true,
        aRappeler: [
          echeance('2026-12-31'),
          echeance('2027-01-20'),
          echeance('2027-01-20', 'Autre chose'),
        ],
      );
      final jours = [for (final a in p) '${a.quand.month}-${a.quand.day}'];
      expect(jours.toSet(), hasLength(jours.length));
      expect({for (final a in p) a.id}, hasLength(p.length));
      for (final a in p) {
        expect(a.quand.hour, inInclusiveRange(7, 21));
      }
      expect(
        p.firstWhere((a) => a.quand.day == 28).texte,
        contains('Faire ses copies'),
      );
      expect(p.last.titre, '📌 2 choses à faire bientôt');
    });
  });

  group('La vérification en arrière-plan', () {
    late Reglages reglages;
    setUp(() async {
      SharedPreferences.setMockInitialValues({
        'avis_dossiers': true,
        'avis_failles': true,
        'dossiers_suivis': ['46'],
        'appareils': ['iphone'],
      });
      reglages = Reglages(await SharedPreferences.getInstance());
    });

    final faille = article(
      1,
      titre: 'iOS 27.3.1 : une faille déjà exploitée, mise à jour à faire',
    );
    final episode = article(2, titre: 'GTA VI, un mois après', rubriques: [46]);

    AvisImmediat? choisir(List nouveaux, {int heure = 12, bool deja = false}) =>
        choisirAvis(
          maintenant: DateTime(2026, 12, 24, heure),
          nouveaux: nouveaux.cast(),
          reglages: reglages,
          dossiers: const {46: 'GTA VI'},
          dejaUnAujourdhui: deja,
        );

    test('la faille d’un appareil coché passe devant', () {
      final a = choisir([episode, faille]);
      expect(a?.urgent, isTrue);
      expect(a?.titre, '⚠️ iPhone\u00a0: à lire aujourd’hui');
    });

    test('un dossier suivi, une seule fois par jour', () {
      expect(choisir([episode])?.titre, startsWith('📂 GTA VI'));
      expect(choisir([episode], deja: true), isNull);
      expect(choisir([faille], deja: true)?.urgent, isTrue);
    });

    test('silence de 22 h à 7 h', () {
      for (final h in [22, 23, 0, 6]) {
        expect(choisir([faille, episode], heure: h), isNull);
      }
    });

    test('rien pour un appareil qu’on n’a pas', () async {
      await reglages.basculerAppareil('iphone');
      expect(choisir([faille]), isNull);
    });
  });

  group('Chaque nouvel article', () {
    // Du plus récent au plus ancien, un par heure, comme le site les donne.
    List<Article> parus(List<int> ids) => [
      for (final (i, id) in ids.indexed)
        article(
          id,
          titre: 'Article $id',
          date: midi.subtract(Duration(hours: i)),
        ),
    ];
    List<int> depuis(List<int> liste, Set<int> connus) => [
      for (final a in parusDepuis(parus(liste), connus)) a.id,
    ];

    test('est éteint au départ', () async {
      SharedPreferences.setMockInitialValues({});
      final r = Reglages(await SharedPreferences.getInstance());
      expect(r.avis(Avis.publications), isFalse);
    });

    test('ne retient que ce que le lecteur n’a pas vu', () {
      expect(depuis([9, 8, 7, 6], {8, 7, 6}), [9]);
      expect(depuis([9, 8, 7, 6], {9, 8, 7, 6}), isEmpty);
      // Une parution antidatée se glisse sous la dernière : elle compte.
      expect(depuis([9, 8, 7, 6], {9, 7, 6}), [8]);
      // L'app n'avait montré que les deux premiers : la suite est plus vieille.
      expect(depuis([9, 8, 7, 6], {8, 7}), [9]);
      expect(depuis([9, 8, 7, 6], {3, 2}), [9, 8, 7, 6]);
    });

    test('a sa notification, qui ouvre l’article', () {
      final a = annoncer(maintenant: midi, nouveaux: parus([9, 8]));
      expect([for (final x in a) x.texte], ['Article 8', 'Article 9']);
      expect(a.last.titre, '📰 Nouvel article');
      expect(a.last.lien, 'lebienheureux://article/9');
      expect({for (final x in a) x.id}, hasLength(2));
      expect(annoncer(maintenant: midi, nouveaux: const []), isEmpty);
    });

    test('au-delà de trois, une seule pour tous', () {
      expect(
        annoncer(maintenant: midi, nouveaux: parus([9, 8, 7])),
        hasLength(3),
      );
      final a = annoncer(maintenant: midi, nouveaux: parus([9, 8, 7, 6]));
      expect(a.single.titre, '📰 4 nouveaux articles');
      expect(a.single.texte, 'Article 9\nArticle 8\nArticle 7\nArticle 6');
      expect(a.single.lien, 'lebienheureux://journal');
    });

    test('attend 7 h, puis raconte la nuit', () {
      final nuit = [article(9, date: DateTime(2026, 12, 23, 23, 30))];
      for (final h in [0, 3, 6]) {
        expect(
          annoncer(maintenant: DateTime(2026, 12, 24, h), nouveaux: nuit),
          isEmpty,
        );
      }
      expect(
        annoncer(maintenant: DateTime(2026, 12, 24, 7), nouveaux: nuit),
        hasLength(1),
      );
    });

    test('se tait sur ce qui a plus d’un jour', () {
      expect(
        annoncer(
          maintenant: midi,
          nouveaux: [article(9, date: DateTime(2026, 12, 23, 11))],
        ),
        isEmpty,
      );
    });
  });
}
