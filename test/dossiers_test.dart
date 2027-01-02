import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lebienheureux/widgets/barre_onglets.dart';
import 'package:lebienheureux/widgets/manchette.dart';
import 'package:lebienheureux/widgets/en_tete.dart';
import 'package:lebienheureux/screens/dossier_screen.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lebienheureux/widgets/dossier_carte.dart';
import 'package:lebienheureux/widgets/journal_bits.dart';

import 'fixtures.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));
  setUp(mockHomeWidget);

  MockClient clientAvecDossiers() {
    final base = fakeWordPress(
      [
        [
          for (var i = 1; i <= 7; i++)
            wpPost(
              id: i,
              title: 'Article $i du journal',
              imageUrl: 'https://exemple.be/$i',
              categoryId: i == 2 ? 46 : 1,
              date: DateTime.utc(2026, 12, 24, 18 - i),
            ),
        ],
      ],
      byCategory: {
        46: [
          wpPost(
            id: 2,
            title: 'Dernier épisode GTA VI',
            imageUrl: 'https://exemple.be/gta1',
            categoryId: 46,
            date: DateTime.utc(2026, 12, 24, 16),
          ),
          wpPost(
            id: 201,
            title: 'Épisode précédent sur PC',
            imageUrl: 'https://exemple.be/gta2',
            categoryId: 46,
            date: DateTime.utc(2026, 12, 20, 10),
          ),
          wpPost(
            id: 202,
            title: 'Tout premier épisode',
            imageUrl: 'https://exemple.be/gta3',
            categoryId: 46,
            date: DateTime.utc(2026, 12, 8, 10),
          ),
        ],
      },
    );
    return MockClient((req) async {
      if (req.url.path.endsWith('/categories')) {
        return http.Response.bytes(
          utf8.encode(
            jsonEncode([
              ...wpCategories,
              {
                'id': 46,
                'name': 'GTA VI sur PC',
                'slug': 'gta-vi',
                'count': 22,
                'parent': 19,
                'description':
                    'Le suivi du jeu.\n## Où en est-on\n'
                    '- Sortie console passée.\n',
                'meta': {
                  'lbn_compteur': '45',
                  'lbn_compteur_legende': 'projets amateurs sur PC',
                },
              },
            ]),
          ),
          200,
          headers: {'content-type': 'application/json; charset=UTF-8'},
        );
      }
      return http.Response.fromStream(
        await base.send(http.Request(req.method, req.url)),
      );
    });
  }

  testWidgets('la une met en avant les dossiers et mène à la chronologie', (
    t,
  ) async {
    await lancer(
      t,
      client: clientAvecDossiers(),
      telephone: faux(maintenant: DateTime(2026, 12, 24, 19)),
    );

    await ouvrirToutLeJournal(t);

    await t.scrollUntilVisible(
      find.text('GTA VI sur PC'),
      300,
      scrollable: leDefilement(),
    );
    await t.pumpAndSettle();

    expect(find.byType(CarteDossier), findsNWidgets(2));
    expect(find.text('GTA VI sur PC'), findsOneWidget);
    expect(find.text('45'), findsOneWidget);
    expect(find.text('NOUVEL ÉPISODE'), findsOneWidget);

    // Toucher une carte ouvre la page du dossier avec dernier épisode en tête.
    await t.tap(find.text('GTA VI sur PC'));
    await t.pumpAndSettle();

    // La chronologie commence sans défiler, la plus récente en tête.
    final kicker = find.text('DERNIER ÉPISODE · 24 DÉCEMBRE 2026');
    expect(t.getTopLeft(kicker).dy, lessThan(500));
    expect(find.text('22 épisodes, le plus récent en premier.'), findsOne);
    expect(find.text('Dernier épisode GTA VI'), findsOneWidget);
    expect(find.byType(ArticleImage), findsAtLeast(1));

    await t.scrollUntilVisible(
      find.text('Tout premier épisode'),
      250,
      scrollable: leDefilement(),
    );
    await t.pumpAndSettle();
    expect(find.text('Épisode précédent sur PC'), findsOneWidget);
    expect(find.text('ÉPISODE 21 · 20 DÉCEMBRE 2026'), findsOneWidget);
  });

  testWidgets('l’état des lieux est plié et s’ouvre d’un toucher', (t) async {
    await lancer(
      t,
      client: clientAvecDossiers(),
      telephone: faux(maintenant: DateTime(2026, 12, 24, 19)),
    );
    await t.tap(find.text('Dossiers'));
    await t.pumpAndSettle();
    await t.tap(find.text('GTA VI sur PC'));
    await t.pumpAndSettle();

    expect(find.text('1 fait'), findsOneWidget);
    expect(find.text('Sortie console passée.'), findsNothing);
    await t.tap(find.text('L’essentiel du dossier'));
    await t.pumpAndSettle();
    expect(find.textContaining('Sortie console passée.'), findsOneWidget);
    await t.tap(find.text('REPLIER'));
    await t.pumpAndSettle();
    expect(find.textContaining('Sortie console passée.'), findsNothing);
  });

  testWidgets(
    '« Tous les dossiers › » dans Le Journal ouvre l’onglet Dossiers',
    (t) async {
      await lancer(
        t,
        client: clientAvecDossiers(),
        telephone: faux(maintenant: DateTime(2026, 12, 24, 19)),
      );

      await ouvrirToutLeJournal(t);

      await t.scrollUntilVisible(
        find.text('TOUS LES DOSSIERS ›'),
        300,
        scrollable: leDefilement(),
      );
      await t.pumpAndSettle();

      await t.tap(find.text('TOUS LES DOSSIERS ›'));
      await t.pumpAndSettle();

      expect(find.text('Les dossiers'), findsOneWidget);
      expect(find.byType(CarteDossier), findsNWidgets(2));
    },
  );

  testWidgets('le grand en-tête et les onglets partout dans le journal', (
    t,
  ) async {
    await lancer(
      t,
      client: clientAvecDossiers(),
      telephone: faux(maintenant: DateTime(2026, 12, 24, 19)),
    );
    final enTete = find.byType(EnTete);
    Finder onglet(String nom) => find.descendant(
      of: find.byType(BarreOnglets).last,
      matching: find.text(nom),
    );
    final manchette = t.getCenter(find.byType(Manchette).first);
    for (final nom in ['Dossiers', 'À faire', 'Secours']) {
      await t.tap(onglet(nom));
      await t.pumpAndSettle();
      expect(enTete.hitTestable(), findsOne, reason: nom);
      // Il ne bouge pas d'un onglet à l'autre.
      final ici = find.descendant(of: enTete, matching: find.byType(Manchette));
      expect((t.getCenter(ici) - manchette).distance, lessThan(.5));
    }

    await t.tap(onglet('Dossiers'));
    await t.pumpAndSettle();
    await t.tap(find.text('GTA VI sur PC'));
    await t.pumpAndSettle();
    expect(enTete.hitTestable(), findsOne);
    expect(onglet('Dossiers').hitTestable(), findsOne);

    // Une fois l'en-tête monté, la petite manchette ramène à la une.
    await t.drag(laPage(), const Offset(0, -300));
    await t.pumpAndSettle();
    expect(enTete.hitTestable(), findsNothing);
    expect(find.byType(ManchetteRetour).hitTestable(), findsOne);

    await t.tap(onglet('Secours'));
    await t.pumpAndSettle();
    expect(find.byType(DossierScreen), findsNothing);
    expect(enTete.hitTestable(), findsOne);

    // Retoucher l'en-tête, puis « Journal » : la couverture, tout en haut.
    await t.tap(enTete);
    await t.pumpAndSettle();
    await descendreLaCouverture(t, find.text('Tout le journal'));
    await t.tap(onglet('Journal'));
    await t.pumpAndSettle();
    expect(t.getCenter(find.byType(Manchette).first), manchette);
  });

  testWidgets(
    'les cartes dossiers restent lisibles en très grands caractères',
    (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);

      await lancer(
        t,
        taille: const Size(320, 568),
        client: clientAvecDossiers(),
        telephone: faux(maintenant: DateTime(2026, 12, 24, 19)),
      );

      await ouvrirToutLeJournal(t);
      await t.scrollUntilVisible(
        find.text('GTA VI sur PC'),
        300,
        scrollable: leDefilement(),
      );
      await t.pumpAndSettle();
      expect(find.byType(CarteDossier), findsAtLeast(1));
    },
  );

  testWidgets('le ruban des dossiers commence toujours par le premier', (
    t,
  ) async {
    await lancer(
      t,
      client: clientAvecDossiers(),
      telephone: faux(maintenant: DateTime(2026, 12, 24, 19)),
    );
    await ouvrirToutLeJournal(t);

    final ruban = find.ancestor(
      of: find.byType(CarteDossier),
      matching: find.byWidgetPredicate(
        (w) =>
            w is SingleChildScrollView && w.scrollDirection == Axis.horizontal,
      ),
    );
    for (var i = 0; i < 12 && ruban.evaluate().isEmpty; i++) {
      await t.dragFrom(const Offset(195, 600), const Offset(0, -150));
      await t.pumpAndSettle();
    }
    final defilement = find.descendant(
      of: ruban.first,
      matching: find.byType(Scrollable),
    );
    expect(t.state<ScrollableState>(defilement).position.pixels, 0);
  });
}
