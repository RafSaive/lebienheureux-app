import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lebienheureux/util/dates.dart';
import 'package:lebienheureux/widgets/journal_bits.dart';
import 'package:lebienheureux/widgets/journal_plie.dart';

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

  testWidgets('« J’ai tout mon temps » ouvre tout le journal', (t) async {
    await ouvrir(t);
    await t.tap(find.textContaining('J’ai tout mon temps'));
    await t.pumpAndSettle();
    expect(find.text('Article 0').hitTestable(), findsOne);
    await jusqua(t, find.text('HIER, MERCREDI 23 DÉCEMBRE'));
    await jusqua(t, find.text('MARDI 22 DÉCEMBRE'));
  });

  testWidgets('à la fin de la pause, le journal plié s’ouvre', (t) async {
    await ouvrir(t);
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
    await t.tap(find.text('À LA UNE'));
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
    await t.tap(find.text('À LA UNE'));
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
}
