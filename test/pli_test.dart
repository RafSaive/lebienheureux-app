import 'dart:convert';

import 'package:http/testing.dart';
import 'package:http/http.dart' as http;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lebienheureux/models/pli.dart';
import 'package:lebienheureux/screens/couverture.dart';
import 'package:lebienheureux/state/memoire.dart';
import 'package:lebienheureux/widgets/journal_bits.dart';

import 'fixtures.dart';

void main() {
  DateTime heure(int h) => DateTime(2026, 12, 24, h);
  final liste = [
    article(1, date: heure(19), uneFin: heure(23)),
    article(2, date: heure(14)),
    article(3, date: heure(9), modifie: heure(18)),
    article(3, date: heure(9)),
    article(4, date: heure(-2)),
  ];
  test('Le pli compte les parutions, une seule fois, sans les corrections', () {
    final flux = [...liste];
    final pli = Pli(flux, heure(20), heure(10));
    flux.clear();
    expect(pli.annonce, '2 titres depuis 10 h');
    expect(pli.options.map((c) => c.articles.length), [2, 1, 3]);
    expect(pli.complet.articles.map((a) => a.id), [1, 2, 3]);
    expect(pli.une.id, 1);
    expect(Pli(liste, heure(20), heure(17)).annonce, '1 titre depuis 17 h');
    expect(
      Pli(liste, heure(20), heure(20)).annonce,
      'À jour · 3 titres aujourd’hui',
    );
    for (final visite in [null, heure(-1)]) {
      expect(Pli(liste, heure(20), visite).annonce, '3 titres aujourd’hui');
    }
  });

  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await chargerPolices();
  });
  setUp(mockHomeWidget);

  testWidgets('Rien de neuf : la une garde sa photo, la lecture se reprend', (
    t,
  ) async {
    await lancer(
      t,
      telephone: faux(maintenant: heure(20)),
      client: fakeWordPress([
        [
          wpPost(
            id: 1,
            title: 'La une du jour',
            date: heure(16),
            imageUrl: 'https://exemple.be/1',
          ),
          wpPost(id: 2, title: 'Un titre entamé', date: heure(9)),
        ],
      ]),
      reglages: {
        'accueil_fait': true,
        'memoire': jsonEncode({
          'vuLe': heure(18).toIso8601String(),
          'visiteAvant': heure(18).toIso8601String(),
          'lectures': [
            Lecture(
              id: 2,
              titre: 'Un titre entamé',
              lien: 'https://lebienheureux.be/?p=2',
              luLe: heure(17),
              modifie: heure(9),
              position: 0.4,
            ).toJson(),
          ],
        }),
      },
    );
    expect(find.text('À jour · 2 titres aujourd’hui'), findsOne);
    expect(
      find.descendant(
        of: find.byType(Vedette),
        matching: find.byType(ArticleImage),
      ),
      findsOne,
    );
    await t.ensureVisible(find.text('Reprendre ma lecture'));
    await t.pumpAndSettle();
    await t.tap(find.text('Reprendre ma lecture'));
    await t.pumpAndSettle();
    expect(find.text('2 sur 2'), findsOne);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Déplier'));
    await t.pumpAndSettle();
    await t.tap(find.text('Déplier'));
    await t.pumpAndSettle();
    expect(find.text('Les 2 titres'), findsOne);
  });

  testWidgets('Un article ouvert va chercher ses photos, même jamais vues', (
    t,
  ) async {
    await lancer(
      t,
      telephone: faux(maintenant: heure(20)),
      client: fakeWordPress([
        [
          wpPost(
            id: 1,
            title: 'Un article illustré',
            date: heure(16),
            imageUrl: 'https://exemple.be/une',
            content: '<p>Texte.</p><img src="https://exemple.be/schema.png">',
          ),
        ],
      ]),
    );
    await t.tap(find.text('Un article illustré'));
    await t.pumpAndSettle();
    Finder photo(String url) => find.byWidgetPredicate((w) {
      if (w is! Image) return false;
      final image = w.image;
      final source = image is ResizeImage ? image.imageProvider : image;
      return source is CachedNetworkImageProvider && source.url == url;
    });
    expect(photo('https://exemple.be/une-une.jpg'), findsOne);
    expect(photo('https://exemple.be/schema.png'), findsOne);
  });

  testWidgets(
    'Sans réseau ni photo, une copie datée reste lisible et Secours accessible',
    (t) async {
      await lancer(
        t,
        telephone: faux(maintenant: heure(20)),
        client: MockClient(
          (_) async => throw http.ClientException('Hors réseau'),
        ),
        reglages: {
          'accueil_fait': true,
          'list:home': jsonEncode([
            article(1, titre: 'Le journal emporté').toJson(),
          ]),
        },
      );
      expect(find.textContaining('Hors ligne'), findsOne);
      expect(find.byType(ArticleImage), findsNothing);
      await t.tap(find.text('Le journal emporté'));
      await t.pumpAndSettle();
      expect(find.text('Contenu.', findRichText: true), findsOne);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      await t.tap(find.text('Secours'));
      await t.pumpAndSettle();
      expect(find.textContaining('Secours'), findsWidgets);
    },
  );

  testWidgets(
    'La poignée se lève au relâcher, le défilement ne la déclenche pas',
    (t) async {
      await lancer(
        t,
        telephone: faux(maintenant: heure(20)),
        client: fakeWordPress([
          [
            for (final a in liste.take(3))
              wpPost(
                id: a.id,
                title: 'Page ${a.id}',
                date: a.date,
                imageUrl: 'https://exemple.be/${a.id}',
              ),
          ],
        ]),
      );
      expect(find.text('Page 1'), findsOne);
      await t.drag(find.text('Page 1'), const Offset(0, -65));
      await t.pumpAndSettle();
      expect(find.byType(LesTitres), findsNothing);
      final poignee = find.byType(Poignee);
      await t.ensureVisible(poignee);
      final doigt = await t.startGesture(t.getCenter(poignee));
      await doigt.moveBy(const Offset(0, -90));
      await t.pump();
      expect(find.byType(LesTitres), findsNothing);
      await doigt.up();
      await t.pumpAndSettle();
      expect(find.text('Les 3 titres'), findsOne);
      expect(find.byType(ArticleImage), findsNWidgets(3));
      await t.tap(find.text('Changer'));
      await t.pumpAndSettle();
      await t.tap(find.text('Depuis 17 h'));
      await t.pumpAndSettle();
      expect(find.byType(LigneTitre), findsOne);
      await t.tap(find.text('Page 1'));
      await t.pumpAndSettle();
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      expect(find.text('Lu'), findsOne);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      await t.tap(find.text('Déplier'));
      await t.pumpAndSettle();
      expect(find.text('Les 3 titres'), findsOne);
    },
    variant: TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );
}
