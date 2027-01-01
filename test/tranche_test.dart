import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lebienheureux/state/memoire.dart';
import 'package:lebienheureux/widgets/coin_corne.dart';
import 'package:lebienheureux/widgets/tranche.dart';
import 'package:provider/provider.dart';

import 'fixtures.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await chargerPolices();
  });
  setUp(mockHomeWidget);

  Future<void> ouvrir(WidgetTester t, List<Uri> requetes) async {
    await lancer(
      t,
      client: fakeWordPress([
        [
          for (var i = 1; i <= 13; i++)
            wpPost(id: i, title: 'Titre $i', content: '<p>Corps $i.</p>'),
        ],
      ], requests: requetes),
    );
    await t.tap(find.text('Titre 1'));
    await t.pumpAndSettle();
  }

  testWidgets('Un favori sans photo plie le papier, y compris au retour', (
    t,
  ) async {
    await ouvrir(t, []);
    await t.tap(find.byTooltip('Garder pour la prochaine pause'));
    await t.pumpAndSettle();
    expect(
      t.widgetList<Coin>(find.byType(Coin)).any((c) => c.taille == 42),
      isTrue,
    );
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(
      t.widgetList<Coin>(find.byType(Coin)).any((c) => c.taille == 22),
      isTrue,
    );
  });

  testWidgets(
    'On parcourt la tranche sans ouvrir les articles survolés',
    (t) async {
      final requetes = <Uri>[];
      await ouvrir(t, requetes);
      final memoire = t.element(find.text('1 sur 13')).read<Memoire>();
      final avant = [...requetes];
      await t.tap(find.text('1 sur 13'));
      await t.pumpAndSettle();
      expect(find.byType(Tranche), findsOneWidget);
      await t.tap(find.text('2'));
      await t.pumpAndSettle();
      expect(find.text('PAGE 2 SUR 13'), findsOne);
      final geste = await t.startGesture(t.getCenter(find.text('2')));
      await geste.moveBy(const Offset(44, 0));
      await geste.moveBy(const Offset(44, 0));
      await t.pump();
      expect(find.text('PAGE 4 SUR 13'), findsOne);
      await geste.up();
      await t.pumpAndSettle();
      expect(find.byType(Tranche), findsOne);
      expect(memoire.ouverts, {1});
      expect(requetes, avant);
      await t.tap(find.text('Titre 4'));
      await t.pumpAndSettle();
      expect(find.text('4 sur 13'), findsOne);
      expect(memoire.ouverts, {1, 4});
      await t.tap(find.text('4 sur 13'));
      await t.pumpAndSettle();
      final doigt = await t.startGesture(t.getCenter(find.text('4')));
      await doigt.moveTo(Offset(387, t.getCenter(find.text('4')).dy));
      await doigt.moveBy(const Offset(1, 0));
      await t.pump(const Duration(seconds: 2));
      await doigt.up();
      await t.pumpAndSettle();
      expect(find.text('13').hitTestable(), findsOne);
      expect(memoire.ouverts, {1, 4});
    },
    variant: TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('Les très grands caractères remplacent la bande par une liste', (
    t,
  ) async {
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await ouvrir(t, []);
    await t.tap(find.text('1 sur 13'));
    await t.pumpAndSettle();
    expect(find.text('Précédent'), findsOne);
    await t.tap(find.text('Suivant'));
    await t.pumpAndSettle();
    expect(find.text('PAGE 2 SUR 13'), findsOne);
    await t.tap(find.text('Liste'));
    await t.pumpAndSettle();
    expect(find.text('3. Titre 3'), findsOne);
  });
}
