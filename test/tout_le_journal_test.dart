import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lebienheureux/util/dates.dart';
import 'package:lebienheureux/widgets/journal_bits.dart';
import 'package:lebienheureux/widgets/journal_plie.dart';
import 'package:lebienheureux/widgets/tiles.dart';

import 'fixtures.dart';

/// De l'écran d'ouverture au plus ancien article : des photos, une porte vers
/// tout le journal, et un défilement qui ne s'arrête qu'au premier numéro.
void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));
  setUp(mockHomeWidget);

  final noel = DateTime(2026, 12, 24, 20, 12);

  /// Six pages de vingt articles, quatre par jour en remontant le temps.
  List<List<Map<String, dynamic>>> pages() => [
    for (var p = 0; p < 6; p++)
      [
        for (var i = p * 20; i < p * 20 + 20; i++)
          wpPost(
            id: 1000 - i,
            title: 'Article $i',
            imageUrl: 'https://exemple.be/$i',
            content: minutesDeTexte(1),
            date: DateTime.utc(
              2026,
              12,
              24,
              17,
            ).subtract(Duration(days: i ~/ 4, hours: i % 4)),
          ),
      ],
  ];

  Future<void> ouvrir(WidgetTester t, {http.Client? client}) => lancer(
    t,
    client: client ?? fakeWordPress(pages()),
    telephone: faux(maintenant: noel),
  );

  Future<void> jusqua(WidgetTester t, Finder quoi) async {
    await t.scrollUntilVisible(
      quoi,
      300,
      maxScrolls: 60,
      scrollable: find.byType(Scrollable).last,
    );
    await t.pumpAndSettle();
  }

  Finder liste() => find.byType(ListView).last;

  Future<void> descendre(WidgetTester t, {int fois = 1}) async {
    for (var i = 0; i < fois; i++) {
      await t.drag(liste(), const Offset(0, -700));
      await t.pumpAndSettle();
    }
  }

  for (final minutes in [2, 5, 10]) {
    testWidgets('$minutes min : chaque article de la pause a sa photo', (
      t,
    ) async {
      await ouvrir(t);
      await t.tap(find.text('$minutes min'));
      await t.pumpAndSettle();
      expect(find.byType(ArticleImage), findsWidgets);
      final hautPhoto = t.getTopLeft(find.byType(ArticleImage).first).dy;
      expect(hautPhoto, lessThan(500), reason: 'visible sans défiler');
    });
  }

  testWidgets('« Tout lire » ouvre tout le journal', (t) async {
    await ouvrir(t);
    await t.tap(find.text('5 min'));
    await t.pumpAndSettle();
    await jusqua(t, find.text('Tout lire'));
    await t.tap(find.text('Tout lire'));
    await t.pumpAndSettle();
    expect(find.text('Article 0').hitTestable(), findsOne);
    await jusqua(t, find.text('HIER, MERCREDI 23 DÉCEMBRE'));
    await jusqua(t, find.text('MARDI 22 DÉCEMBRE'));
  });

  testWidgets('à la fin de la pause, le journal plié s’ouvre', (t) async {
    await ouvrir(t);
    await t.tap(find.text('5 min'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('Ouvrir le journal ›'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await t.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(JournalPlie),
        matching: find.byType(ArticleImage),
      ),
      findsNWidgets(3),
    );
    await t.tap(find.text('Ouvrir le journal ›'));
    await t.pumpAndSettle();
    expect(find.byType(JournalPlie).hitTestable(), findsNothing);
    await jusqua(t, find.text('Article 19'));
  });

  testWidgets('le journal défile jusqu’au premier numéro', (t) async {
    await ouvrir(t);
    await t.tap(find.text('Journal'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.textContaining('Fin du rouleau'),
      1500,
      maxScrolls: 60,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Article 119'), findsOne);

    // Et l'on remonte d'un geste.
    await t.tap(find.byTooltip('Revenir en haut'));
    await t.pumpAndSettle();
    expect(find.text('Article 0').hitTestable(), findsOne);
    expect(find.byTooltip('Revenir en haut'), findsNothing);
  });

  testWidgets('une panne en route se répare d’un geste', (t) async {
    var panne = false;
    var demandes = 0;
    final site = fakeWordPress(pages());
    await ouvrir(
      t,
      client: MockClient((r) async {
        final q = r.url.queryParameters;
        if (q['page'] == '3') demandes++;
        if (panne) throw const SocketException('tunnel');
        return http.Response.fromStream(
          await site.send(http.Request(r.method, r.url)),
        );
      }),
    );
    await t.tap(find.text('Journal'));
    await t.pumpAndSettle();
    await descendre(t);
    panne = true;
    await t.scrollUntilVisible(
      find.text('Réessayer'),
      1500,
      maxScrolls: 30,
      scrollable: find.byType(Scrollable).last,
    );
    await t.pumpAndSettle();
    final avant = demandes;
    await t.pump(const Duration(seconds: 5));
    expect(demandes, avant, reason: 'pas d’acharnement sans réseau');

    panne = false;
    await t.tap(find.text('Réessayer'));
    await t.pumpAndSettle();
    expect(find.text('Réessayer'), findsNothing);
    await descendre(t, fois: 2);
    expect(find.text('La suite n’est pas arrivée.'), findsNothing);
  });

  test('chaque journée a son titre', () {
    expect(teteDeJournee(noel, noel), 'Plus tôt aujourd’hui');
    expect(
      teteDeJournee(DateTime(2026, 12, 23, 23), noel),
      'Hier, mercredi 23 décembre',
    );
    expect(teteDeJournee(DateTime(2026, 12, 1), noel), 'Mardi 1er décembre');
    expect(
      teteDeJournee(DateTime(2026, 12, 31), DateTime(2027, 1, 2)),
      'Jeudi 31 décembre 2026',
    );
  });

  testWidgets('les titres sous la une et les rubriques ont leur photo', (
    t,
  ) async {
    await lancer(
      t,
      taille: const Size(390, 4000),
      telephone: faux(maintenant: noel),
      client: fakeWordPress(
        [
          [
            for (var i = 0; i < 6; i++)
              wpPost(
                id: 100 - i,
                title: 'Titre $i',
                imageUrl: i == 3 ? null : 'https://exemple.be/$i',
                date: DateTime.utc(2026, 12, 24, 16 - i),
              ),
          ],
        ],
        byCategory: {
          4: [
            wpPost(
              id: 201,
              title: 'Expliqué 1',
              category: 'Bien expliqu&eacute;',
              categoryId: 4,
              imageUrl: 'https://exemple.be/e1',
            ),
            wpPost(
              id: 202,
              title: 'Expliqué 2',
              category: 'Bien expliqu&eacute;',
              categoryId: 4,
              imageUrl: 'https://exemple.be/e2',
            ),
          ],
        },
      ),
    );
    await t.tap(find.text('Journal'));
    await t.pumpAndSettle();

    // 5 titres sous la une + 1 second article de rubrique = 6 VignetteTile.
    expect(find.byType(VignetteTile), findsNWidgets(6));
    // L'article sans photo (Titre 3) s'affiche sans image ; les autres en ont.
    expect(find.text('Titre 3'), findsOneWidget);
    expect(find.byType(ArticleImage), findsNWidgets(7));
  });

  testWidgets('un article épinglé ressort sous la une avec « À LA UNE »', (
    t,
  ) async {
    final debut = DateTime.utc(2026, 12, 24, 12).millisecondsSinceEpoch ~/ 1000;
    await lancer(
      t,
      taille: const Size(390, 4000),
      telephone: faux(maintenant: noel),
      client: fakeWordPress([
        [
          wpPost(
            id: 1,
            title: 'Le tout dernier',
            imageUrl: 'https://exemple.be/1',
            date: DateTime.utc(2026, 12, 24, 18),
          ),
          wpPost(
            id: 2,
            title: 'Un autre sujet',
            imageUrl: 'https://exemple.be/2',
            date: DateTime.utc(2026, 12, 24, 17),
          ),
          wpPost(
            id: 3,
            title: 'Le sujet épinglé',
            imageUrl: 'https://exemple.be/3',
            date: DateTime.utc(2026, 12, 24, 12),
            meta: {'lbn_une_debut': debut, 'lbn_une_heures': 24},
          ),
        ],
      ]),
    );
    await t.tap(find.text('Journal'));
    await t.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(VignetteTile),
        matching: find.text('À LA UNE'),
      ),
      findsOneWidget,
    );
    expect(find.text('Le sujet épinglé'), findsOneWidget);
    expect(
      t.getTopLeft(find.text('Le sujet épinglé')).dy,
      lessThan(t.getTopLeft(find.text('Un autre sujet')).dy),
    );
  });
}
