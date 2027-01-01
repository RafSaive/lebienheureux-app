import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'fixtures.dart';

/// L'iPhone a un élastique en bas de page, Android non : le geste est essayé
/// sur les deux.
const _telephones = {TargetPlatform.iOS, TargetPlatform.android};

void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await chargerPolices();
  });
  setUp(mockHomeWidget);

  Future<void> allerEnBas(WidgetTester t) async {
    final vue = find.byType(CustomScrollView).last;
    for (var i = 0; i < 12; i++) {
      final pos = t.widget<CustomScrollView>(vue).controller!.position;
      if (pos.extentAfter <= 1) break;
      await t.drag(vue, const Offset(0, -350));
      await t.pumpAndSettle();
    }
  }

  testWidgets('tirer volontairement en bas d’article ouvre le suivant', (
    t,
  ) async {
    await lancer(
      t,
      client: fakeWordPress([
        [
          wpPost(
            id: 1,
            title: 'Premier article à lire',
            content: '<p>Texte court du premier article.</p>',
          ),
          wpPost(
            id: 2,
            title: 'Deuxième article du jour',
            content: '<p>Contenu du deuxième article.</p>',
          ),
        ],
      ]),
    );

    await t.tap(find.text('Journal'));
    await t.pumpAndSettle();
    await t.tap(find.text('Premier article à lire'));
    await t.pumpAndSettle();

    await allerEnBas(t);
    expect(find.textContaining('PAGE SUIVANTE ·'), findsOneWidget);
    expect(
      find.text('Contenu du deuxième article.', findRichText: true),
      findsNothing,
    );

    // Un petit geste ne change pas d'article par mégarde.
    await t.drag(find.byType(CustomScrollView).last, const Offset(0, -40));
    await t.pumpAndSettle();
    expect(find.textContaining('PAGE SUIVANTE ·'), findsOneWidget);
    expect(
      find.text('Contenu du deuxième article.', findRichText: true),
      findsNothing,
    );

    // Un vrai geste vers le haut ouvre l'article suivant.
    await t.drag(find.byType(CustomScrollView).last, const Offset(0, -180));
    await t.pumpAndSettle();
    expect(find.text('Deuxième article du jour'), findsOneWidget);
    expect(
      find.text('Contenu du deuxième article.', findRichText: true),
      findsOneWidget,
    );
  }, variant: const TargetPlatformVariant(_telephones));

  testWidgets('un élan venu de plus haut s’arrête en bas', (t) async {
    await lancer(
      t,
      client: fakeWordPress([
        [
          wpPost(id: 1, title: 'Article A', content: '<p>Corps A.</p>' * 40),
          wpPost(id: 2, title: 'Article B', content: '<p>Corps B.</p>'),
        ],
      ]),
    );
    await t.tap(find.text('Journal'));
    await t.pumpAndSettle();
    await t.tap(find.text('Article A'));
    await t.pumpAndSettle();

    for (var i = 0; i < 4; i++) {
      final vue = find.byType(CustomScrollView).last;
      final pos = t.widget<CustomScrollView>(vue).controller!.position;
      if (pos.extentAfter <= 2) break;
      await t.fling(vue, const Offset(0, -500), 6000);
      await t.pumpAndSettle();
    }
    expect(find.textContaining('PAGE SUIVANTE ·'), findsOneWidget);
    expect(find.text('Corps B.', findRichText: true), findsNothing);

    // Remonter puis redescendre du même geste n'ouvre rien non plus.
    final doigt = await t.startGesture(const Offset(195, 300));
    for (final dy in [40.0, 200.0, -40.0, -160.0]) {
      await doigt.moveBy(Offset(0, dy));
      await t.pump();
    }
    await doigt.up();
    await t.pumpAndSettle();
    expect(find.text('Corps B.', findRichText: true), findsNothing);
  }, variant: const TargetPlatformVariant(_telephones));

  testWidgets('aucune invite sur le dernier article de la liste', (t) async {
    await lancer(
      t,
      client: fakeWordPress([
        [
          wpPost(
            id: 1,
            title: 'Seul article de la pause',
            content: '<p>Fin de lecture.</p>',
          ),
        ],
      ]),
    );

    await t.tap(find.text('Journal'));
    await t.pumpAndSettle();
    await t.tap(find.text('Seul article de la pause'));
    await t.pumpAndSettle();

    await allerEnBas(t);
    expect(find.textContaining('PAGE SUIVANTE ·'), findsNothing);
    expect(find.textContaining('Tirez vers le haut'), findsNothing);

    await t.drag(find.byType(CustomScrollView).last, const Offset(0, -200));
    await t.pumpAndSettle();
    // Toujours au bas du même article, le numéro 1.
    expect(find.text('cest.lu/1'), findsOneWidget);
  });

  testWidgets('respecte le réglage d’animations réduites', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await lancer(
      t,
      client: fakeWordPress([
        [
          wpPost(id: 1, title: 'Article A', content: '<p>Corps A.</p>'),
          wpPost(id: 2, title: 'Article B', content: '<p>Corps B.</p>'),
        ],
      ]),
    );

    await t.tap(find.text('Journal'));
    await t.pumpAndSettle();
    await t.tap(find.text('Article A'));
    await t.pumpAndSettle();

    await allerEnBas(t);
    await t.drag(find.byType(CustomScrollView).last, const Offset(0, -180));
    await t.pump();
    await t.pump();
    expect(find.text('Corps B.', findRichText: true), findsOneWidget);
  });
}
