import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lebienheureux/theme.dart';
import 'package:lebienheureux/widgets/article_html.dart';

import 'fixtures.dart';

void main() {
  setUpAll(chargerPolices);

  Future<void> monter(
    WidgetTester t,
    String html, {
    Size taille = const Size(390, 844),
    double echelle = 1.0,
    bool nuit = false,
  }) async {
    t.view.physicalSize = taille * 3;
    t.view.devicePixelRatio = 3;
    t.platformDispatcher.textScaleFactorTestValue = echelle;
    addTearDown(() {
      t.view.reset();
      t.platformDispatcher.clearTextScaleFactorTestValue();
    });
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(nuit ? Encres.nuit() : Encres.jour()),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ArticleHtml(html),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  group('tableaux du journal', () {
    testWidgets('un tableau à 2 colonnes reste un tableau compact', (t) async {
      await monter(
        t,
        '<table><thead><tr><th>Appareil</th><th>Prix</th></tr></thead>'
        '<tbody><tr><td>Pixel 11</td><td>999 €</td></tr>'
        '<tr><td>Pixel 11 Pro</td><td>1 199 €</td></tr></tbody></table>',
      );

      expect(find.byType(TableauJournal), findsOneWidget);
      expect(find.byType(Table), findsOneWidget);
      expect(find.byType(FicheTableau), findsNothing);
      expect(find.text('APPAREIL'), findsOneWidget);
      expect(find.text('Pixel 11'), findsOneWidget);
    });

    testWidgets(
      'un tableau à 3 colonnes courtes passe en fiches en grands caractères',
      (t) async {
        const html =
            '<table><thead><tr><th>Offre</th><th>Prix</th><th>Durée</th></tr></thead>'
            '<tbody><tr><td>Base</td><td>10 €</td><td>1 an</td></tr></tbody></table>';

        await monter(t, html);
        expect(find.byType(Table), findsOneWidget);
        expect(find.byType(FicheTableau), findsNothing);

        await monter(t, html, echelle: 1.6);
        expect(find.byType(Table), findsNothing);
        expect(find.byType(FicheTableau), findsOneWidget);
        expect(find.text('PRIX'), findsOneWidget);
        expect(find.text('DURÉE'), findsOneWidget);
      },
    );

    testWidgets(
      'un tableau à 4 colonnes s’affiche en fiches et garde les liens cliquables',
      (t) async {
        final ouverts = <String>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              const MethodChannel('plugins.flutter.io/url_launcher'),
              (appel) async {
                if (appel.method == 'launch') {
                  ouverts.add((appel.arguments as Map)['url'] as String);
                }
                return true;
              },
            );

        await monter(
          t,
          '<table><thead><tr><th>Modèle</th><th>Août</th>'
          '<th>Janvier</th><th>Boutique</th></tr></thead>'
          '<tbody>'
          '<tr><td>Pixel 11 (256 Go)</td><td>999 €</td>'
          '<td>1 099 €</td><td><a href="https://exemple.be/offre">MediaMarkt</a></td></tr>'
          '<tr><td>Pixel 11 Pro</td><td>1 199 €</td>'
          '<td>1 299 €</td><td>Dès 1 079 €</td></tr>'
          '</tbody></table>',
        );

        expect(find.byType(Table), findsNothing);
        expect(find.byType(FicheTableau), findsNWidgets(2));
        expect(find.text('Pixel 11 (256 Go)'), findsOneWidget);
        expect(find.text('AOÛT'), findsNWidgets(2));
        expect(find.text('JANVIER'), findsNWidgets(2));
        expect(find.text('BOUTIQUE'), findsNWidgets(2));

        await t.tapOnText(find.textRange.ofSubstring('MediaMarkt'));
        await t.pumpAndSettle();
        expect(ouverts, ['https://exemple.be/offre']);
      },
    );

    testWidgets('un tableau à 3 colonnes longues bascule en fiches', (t) async {
      await monter(
        t,
        '<table><thead><tr><th>Service</th><th>Ce qui change</th><th>Date</th></tr></thead>'
        '<tbody><tr><td>Disney+</td>'
        '<td>Blocage progressif du partage hors du foyer principal en Belgique</td>'
        '<td>Janvier 2027</td></tr></tbody></table>',
      );

      expect(find.byType(Table), findsNothing);
      expect(find.byType(FicheTableau), findsOneWidget);
    });

    testWidgets('un tableau sans en-têtes reste lisible sans erreur', (
      t,
    ) async {
      await monter(
        t,
        '<table><tbody><tr><td>Un</td><td>Deux</td></tr></tbody></table>',
      );

      expect(find.byType(TableauJournal), findsNothing);
      expect(find.text('Un', findRichText: true), findsOneWidget);
    });

    testWidgets('aucun débordement sur petit écran en texte × 2', (t) async {
      await monter(
        t,
        '<table><thead><tr><th>Modèle</th><th>Prix officiel</th>'
        '<th>Boutique locale</th><th>Différence</th></tr></thead>'
        '<tbody><tr><td>Pixel 11 Pro XL 512 Go</td><td>1 399 €</td>'
        '<td>1 179 €</td><td>220 € de moins</td></tr></tbody></table>',
        taille: const Size(320, 568),
        echelle: 2.0,
        nuit: true,
      );

      expect(find.byType(FicheTableau), findsOneWidget);
    });
  });
}
