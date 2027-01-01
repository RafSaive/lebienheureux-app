import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lebienheureux/widgets/nav_strip.dart';

import 'fixtures.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  Future<void> launch(WidgetTester tester, {List<Uri>? requests}) async {
    mockHomeWidget();
    await lancer(
      tester,
      client: fakeWordPress(
        [
          [
            wpPost(id: 1, title: '🛰️ Premier article'),
            wpPost(id: 2, title: 'Second article'),
            wpPost(id: 3, title: 'Troisième article'),
          ],
        ],
        byCategory: {
          4: [
            wpPost(
              id: 40,
              title: '🔑 La clé valait 4',
              category: 'Bien expliqu&eacute;',
            ),
            wpPost(
              id: 41,
              title: 'Voyager 1',
              category: 'Bien expliqu&eacute;',
            ),
          ],
        },
        requests: requests,
      ),
    );
  }

  Future<Finder> dansLeBandeau(WidgetTester tester, String rubrique) async {
    final bandeau = find.byType(NavStrip);
    final titre = find.descendant(of: bandeau, matching: find.text(rubrique));
    await tester.scrollUntilVisible(
      titre,
      120,
      scrollable: find.descendant(
        of: bandeau,
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    return titre;
  }

  Future<void> aLaUne(WidgetTester tester) async {
    await tester.tap(find.text('Journal'));
    await tester.pumpAndSettle();
  }

  testWidgets('la une reprend la mise en page du journal', (tester) async {
    await launch(tester);
    await aLaUne(tester);

    expect(find.text('Le Bien Heureux'), findsOneWidget);
    expect(find.text('.be'), findsOneWidget);
    for (final rubrique in ['ACTUALITÉS', 'BIEN EXPLIQUÉ', 'PRATIQUE']) {
      await dansLeBandeau(tester, rubrique);
    }

    expect(find.text('Premier article'), findsOneWidget);
    expect(find.text('🛰️ ACTUALITÉS  •  20 OCTOBRE 2026'), findsOneWidget);
    expect(find.text('Résumé de l’article 1'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('La clé valait 4'),
      300,
      scrollable: find.descendant(
        of: find.byKey(const PageStorageKey('une')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('TOUT VOIR ›'), findsOneWidget);
    expect(find.text('🔑 BIEN EXPLIQUÉ  •  20 OCTOBRE 2026'), findsOneWidget);
  });

  testWidgets('un article n\'apparaît qu\'une fois sur la une', (tester) async {
    mockHomeWidget();
    await lancer(
      tester,
      // Écran très haut : toute la une est construite d'un coup.
      taille: const Size(390, 10000),
      client: fakeWordPress(
        [
          [for (var i = 1; i <= 8; i++) wpPost(id: i, title: 'Article $i')],
        ],
        byCategory: {
          // 2 est déjà dans les titres de une ; 7 serait aussi dans « Les jours précédents ».
          4: [
            wpPost(id: 2, title: 'Article 2'),
            wpPost(id: 7, title: 'Article 7'),
          ],
        },
      ),
    );
    await aLaUne(tester);

    expect(
      find.text('Fin du rouleau\u00a0: vous avez tout lu\u00a0!'),
      findsOneWidget,
    );
    for (var i = 1; i <= 8; i++) {
      expect(find.text('Article $i'), findsOneWidget, reason: 'Article $i');
    }
  });

  testWidgets('on lit un article, on le garde et on passe au suivant', (
    tester,
  ) async {
    await launch(tester);
    await aLaUne(tester);

    await tester.tap(find.text('Premier article'));
    await tester.pumpAndSettle();

    expect(find.text('ACTUALITÉS'), findsOneWidget);
    expect(find.textContaining('1 MIN'), findsOneWidget);
    expect(find.text('1 sur 3'), findsOneWidget);
    expect(find.byTooltip('Écouter l’article'), findsOneWidget);
    expect(find.text('Intertitre', findRichText: true), findsOneWidget);

    await tester.tap(find.byTooltip('Garder pour la prochaine pause'));
    await tester.pump();
    expect(find.byTooltip('Retirer des favoris'), findsOneWidget);

    // Lecture fluide : on glisse vers l'article suivant.
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1500);
    await tester.pumpAndSettle();
    expect(find.text('Second article'), findsWidgets);
    expect(find.byTooltip('Garder pour la prochaine pause'), findsOneWidget);

    // La date et la newsletter restent dans le menu de l'article.
    await tester.tap(find.byTooltip('Cet article'));
    await tester.pumpAndSettle();
    expect(
      find.text('MARDI 20 OCTOBRE  ·  ≈ 1 MIN DE LECTURE'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('NEWSLETTER GRATUITE'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('M’INSCRIRE GRATUITEMENT'), findsOneWidget);
    expect(find.textContaining('abonnement'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('MES FAVORIS'));
    await tester.pumpAndSettle();
    expect(find.text('Premier article'), findsOneWidget);
  });

  testWidgets('un retour rapide dans l\'app ne recharge rien', (tester) async {
    await launch(tester);
    final binding = tester.binding;

    // Retour rapide : rien ne bouge.
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Premier article'), findsOneWidget);
  });

  testWidgets('une rubrique s\'ouvre depuis le bandeau', (tester) async {
    await launch(tester);
    await aLaUne(tester);

    await tester.tap(await dansLeBandeau(tester, 'BIEN EXPLIQUÉ'));
    await tester.pumpAndSettle();
    expect(find.text('Voyager 1'), findsOneWidget);
    expect(find.text('La clé valait 4'), findsOneWidget);
  });
}
