import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lebienheureux/screens/la_der.dart';

import 'fixtures.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await chargerPolices();
  });
  setUp(mockHomeWidget);

  Future<void> feuille(WidgetTester t, {bool pause = false}) async {
    await lancer(
      t,
      client: fakeWordPress([
        [
          wpPost(
            id: 1,
            title: 'La première page',
            content: minutesDeTexte(1.7),
          ),
          if (pause)
            wpPost(id: 2, title: 'À lire encore', content: minutesDeTexte(1.8)),
        ],
      ]),
    );
    if (pause) {
      await t.tap(find.text('2 min'));
      await t.pumpAndSettle();
      expect(find.text('Ma pause de 2 min'), findsOne);
    }
    await t.tap(find.text(pause ? 'Lire ma pause' : 'La première page'));
    await t.pumpAndSettle();
    expect(find.text('1 sur 1'), findsOne);
  }

  testWidgets(
    'Un élan s’arrête au dernier article, un second geste ouvre la der',
    (t) async {
      await feuille(t);
      final vue = find.byType(CustomScrollView).last;
      for (var i = 0; i < 8; i++) {
        if (t.widget<CustomScrollView>(vue).controller!.position.extentAfter <=
            1) {
          break;
        }
        await t.fling(vue, const Offset(0, -550), 6000);
        await t.pumpAndSettle();
      }
      expect(find.byType(LaDer), findsNothing);
      expect(find.text('Terminer').hitTestable(), findsOne);
      final doigt = await t.startGesture(t.getCenter(vue));
      await doigt.moveBy(const Offset(0, -160));
      await t.pump();
      expect(find.byType(LaDer), findsNothing);
      await doigt.up();
      await t.pumpAndSettle();
      expect(find.text('LA DER'), findsOne);
      expect(find.textContaining('Bon appétit'), findsOne);
      expect(find.textContaining('titre à lire'), findsNothing);
      await t.tap(find.text('Refermer le journal'));
      await t.pumpAndSettle();
      expect(find.text('Déplier'), findsOne);
    },
    variant: TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets(
    'Le bord gauche est réservé au retour, le centre permet de terminer',
    (t) async {
      await feuille(t);
      await t.dragFrom(const Offset(12, 300), const Offset(-140, 0));
      await t.pumpAndSettle();
      expect(find.byType(LaDer), findsNothing);
      final geste = await t.startGesture(const Offset(260, 300));
      await geste.moveBy(const Offset(-170, 0));
      await t.pump();
      expect(find.byType(LaDer), findsNothing);
      await geste.up();
      await t.pumpAndSettle();
      expect(find.byType(LaDer), findsOne);
    },
    variant: TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets(
    'La pause se termine au bouton et les autres titres restent accessibles',
    (t) async {
      await feuille(t, pause: true);
      await t.scrollUntilVisible(
        find.text('Terminer'),
        350,
        scrollable: find.byType(Scrollable).last,
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Terminer'));
      await t.pumpAndSettle();
      expect(find.text('LA DER'), findsOne);
      await t.tap(find.text('Le dernier titre à lire'));
      await t.pumpAndSettle();
      expect(find.text('À lire encore'), findsOne);
      expect(find.text('La première page'), findsNothing);
    },
  );
}
