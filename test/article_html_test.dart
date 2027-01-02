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

    testWidgets('un retour à la ligne ne colle pas deux mots', (t) async {
      await monter(
        t,
        '<table><thead><tr><th>Offre</th><th>Détail</th></tr></thead>'
        '<tbody><tr><td>Base</td><td>5G<br>Wi-Fi</td></tr></tbody></table>',
      );
      expect(find.textContaining('5GWi-Fi', findRichText: true), findsNothing);
    });

    testWidgets('des cellules fusionnées gardent le rendu d’origine', (
      t,
    ) async {
      await monter(
        t,
        '<table><thead><tr><th>A</th><th>B</th></tr></thead>'
        '<tbody><tr><td colspan="2">Toute la ligne</td></tr></tbody></table>',
      );
      expect(find.byType(TableauJournal), findsNothing);
      expect(
        find.textContaining('Toute la ligne', findRichText: true),
        findsOneWidget,
      );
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

  group('touches éditoriales', () {
    testWidgets('« En bref » devient un coupon pointillé avec bouton Copier', (
      t,
    ) async {
      String? copie;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (appel) async {
            if (appel.method == 'Clipboard.setData') {
              copie = (appel.arguments as Map)['text'] as String?;
            }
            return null;
          });

      await monter(
        t,
        '<p>Introduction.</p>'
        '<h2>En bref</h2>'
        '<ul><li>Premier point clé.</li><li>Deuxième point utile.</li></ul>'
        '<p>Suite du texte.</p>',
      );

      expect(find.byType(CouponEnBref), findsOneWidget);
      expect(find.text('EN BREF'), findsOneWidget);
      expect(find.byIcon(Icons.content_cut), findsOneWidget);
      expect(find.text('Premier point clé.'), findsOneWidget);
      expect(find.text('Deuxième point utile.'), findsOneWidget);

      await t.tap(find.text('Copier'));
      await t.pump();
      expect(copie, 'En bref\n• Premier point clé.\n• Deuxième point utile.');
      expect(find.text('Copié'), findsOneWidget);

      await t.pump(const Duration(seconds: 3));
      expect(find.text('Copier'), findsOneWidget);
    });

    testWidgets('un bloc de code propose un bouton Copier', (t) async {
      String? copie;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (appel) async {
            if (appel.method == 'Clipboard.setData') {
              copie = (appel.arguments as Map)['text'] as String?;
            }
            return null;
          });

      await monter(
        t,
        '<pre><code>curl -s https://lebienheureux.be/feed/</code></pre>',
      );

      expect(find.byType(BlocCode), findsOneWidget);
      await t.tap(find.text('Copier'));
      await t.pump();
      expect(copie, 'curl -s https://lebienheureux.be/feed/');
      expect(find.text('Copié'), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
    });

    testWidgets('les liens sont soulignés et les puces sont rouges', (t) async {
      await monter(
        t,
        '<p>Voir <a href="https://exemple.be">ce lien</a>.</p>'
        '<ul><li>Un élément</li></ul>'
        '<ol><li>Premier</li></ol>',
      );

      // Le lien est rouge et souligné.
      final encres = Encres.jour();
      final liens = [
        for (final e in find.byType(RichText).evaluate())
          if (e.widget case RichText(:final text))
            if (text.toPlainText().contains('ce lien')) text,
      ];
      expect(liens, isNotEmpty);
      bool aLienSouligne(InlineSpan span) {
        if (span is TextSpan) {
          if ((span.text ?? '').contains('ce lien') &&
              span.style?.decoration == TextDecoration.underline &&
              span.style?.color == encres.rouge) {
            return true;
          }
          return span.children?.any(aLienSouligne) ?? false;
        }
        return false;
      }

      expect(liens.any(aLienSouligne), isTrue);

      // Les puces et numéros reprennent le rouge du journal.
      final puce = t.widget<Text>(find.text('•'));
      expect(puce.style?.color, encres.rouge);
      final numero = t.widget<Text>(find.text('1.'));
      expect(numero.style?.color, encres.rouge);
    });

    testWidgets('le coupon En bref ne déborde pas sur petit écran × 2', (
      t,
    ) async {
      await monter(
        t,
        '<h3>En bref</h3>'
        '<ul><li>Les standards publics peuvent raccrocher aux robots.</li></ul>',
        taille: const Size(320, 568),
        echelle: 2.0,
        nuit: true,
      );

      expect(find.byType(CouponEnBref), findsOneWidget);
    });
  });
}
