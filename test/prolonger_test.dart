import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lebienheureux/services/prolonger.dart';
import 'package:lebienheureux/widgets/journal_bits.dart';

import 'fixtures.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));
  setUp(mockHomeWidget);

  group('choisirProlongements', () {
    test('propose dossier, cité et même sujet en privilégiant les non-lus', () {
      final courant = article(
        1,
        contenu:
            '<p>Voir <a href="https://lebienheureux.be/2026/12/article-20/">'
            'cet article</a> et '
            '<a href="https://lebienheureux.be/2026/12/article-1/">soi-même</a>.</p>',
        rubriques: const [1, 46],
        etiquettes: const [7],
      );
      final suggestions = choisirProlongements(
        article: courant,
        dossierId: 46,
        ouverts: const {10},
        connus: [
          courant,
          article(
            10,
            titre: 'Dossier déjà lu',
            rubriques: const [1, 46],
            date: DateTime(2026, 12, 24),
          ),
          article(
            11,
            titre: 'Dossier pas encore lu',
            rubriques: const [1, 46],
            date: DateTime(2026, 12, 20),
          ),
          article(20, titre: 'L’article cité', rubriques: const [5]),
          article(
            30,
            titre: 'Sur le même sujet',
            rubriques: const [9],
            etiquettes: const [7],
          ),
          article(40, titre: 'Même rubrique', rubriques: const [1]),
        ],
      );

      expect(suggestions, hasLength(3));
      expect(suggestions[0].article.id, 11);
      expect(suggestions[0].raison, RaisonSuite.memeDossier);
      expect(suggestions[1].article.id, 20);
      expect(suggestions[1].raison, RaisonSuite.cite);
      expect(suggestions[2].article.id, 30);
      expect(suggestions[2].raison, RaisonSuite.memeSujet);
    });

    test('complète avec la même rubrique sans doublon', () {
      final courant = article(1, rubriques: const [5]);
      final suggestions = choisirProlongements(
        article: courant,
        ouverts: const {},
        connus: [
          article(2, rubriques: const [5], date: DateTime(2026, 12, 22)),
          article(3, rubriques: const [5], date: DateTime(2026, 12, 23)),
          article(3, rubriques: const [5], date: DateTime(2026, 12, 23)),
          article(4, rubriques: const [1]),
        ],
      );

      expect(suggestions.map((s) => s.article.id), [3, 2]);
      expect(
        suggestions.every((s) => s.raison == RaisonSuite.memeRubrique),
        isTrue,
      );
    });

    test('ignore les articles sans texte et le cas vide', () {
      final courant = article(1, rubriques: const [1]);
      final vide = article(2, contenu: '', rubriques: const [1]);
      expect(
        choisirProlongements(
          article: courant,
          ouverts: const {},
          connus: [courant, vide],
        ),
        isEmpty,
      );
    });
  });

  testWidgets(
    'le menu de l’article montre trois cartes illustrées cliquables',
    (t) async {
      await lancer(
        t,
        client: fakeWordPress([
          [
            wpPost(
              id: 1,
              title: 'Article principal',
              imageUrl: 'https://exemple.be/1',
              categoryId: 1,
              tags: const [42],
              content:
                  '<p>Texte avec <a href="https://lebienheureux.be/2026/10/article-3/">'
                  'un lien interne</a>.</p>',
            ),
            wpPost(
              id: 2,
              title: 'Article juste après',
              imageUrl: 'https://exemple.be/2',
              categoryId: 1,
            ),
            wpPost(
              id: 3,
              title: 'Article cité dans le texte',
              imageUrl: 'https://exemple.be/3',
              categoryId: 5,
            ),
            wpPost(
              id: 4,
              title: 'Article sur le même thème',
              imageUrl: 'https://exemple.be/4',
              categoryId: 9,
              tags: const [42],
            ),
            wpPost(
              id: 5,
              title: 'Autre actualité',
              imageUrl: 'https://exemple.be/5',
              categoryId: 1,
            ),
          ],
        ]),
      );

      await t.tap(find.text('Journal'));
      await t.pumpAndSettle();
      await t.tap(find.text('Article principal'));
      await t.pumpAndSettle();

      await t.tap(find.byTooltip('Cet article'));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('POUR PROLONGER CETTE LECTURE'),
        250,
        scrollable: find.byType(Scrollable).last,
      );
      await t.pumpAndSettle();

      expect(find.text('CITÉ DANS L’ARTICLE'), findsOneWidget);
      expect(find.text('SUR LE MÊME SUJET'), findsOneWidget);
      expect(find.text('MÊME RUBRIQUE'), findsOneWidget);
      expect(find.text('Article cité dans le texte'), findsOneWidget);
      // L'article suivant déjà proposé en bas n'est pas répété dans la liste.
      expect(find.text('Autre actualité'), findsOneWidget);
      expect(find.byType(ArticleImage), findsAtLeast(3));

      // Toucher une carte ouvre l'article suggéré.
      await t.tap(find.text('Article cité dans le texte'));
      await t.pumpAndSettle();
      expect(find.byTooltip('Écouter l’article'), findsOneWidget);
      expect(find.text('Article cité dans le texte'), findsWidgets);
    },
  );

  testWidgets('un article cité mais absent du téléphone n’est pas demandé', (
    t,
  ) async {
    final demandes = <Uri>[];
    await lancer(
      t,
      client: fakeWordPress([
        [
          wpPost(
            id: 1,
            title: 'Article principal',
            categoryId: 1,
            content:
                '<p>Voir <a href="https://lebienheureux.be/2026/10/ancien/">'
                'un ancien article</a>.</p>',
          ),
          wpPost(id: 2, title: 'Article juste après'),
          wpPost(id: 3, title: 'Encore un autre', categoryId: 1),
        ],
      ], requests: demandes),
    );
    await t.tap(find.text('Journal'));
    await t.pumpAndSettle();
    await t.tap(find.text('Article principal'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Cet article'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('POUR PROLONGER CETTE LECTURE'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await t.pumpAndSettle();

    expect(find.text('POUR PROLONGER CETTE LECTURE'), findsOneWidget);
    expect(
      demandes.where(
        (u) =>
            u.path.endsWith('/posts') && u.queryParameters.containsKey('slug'),
      ),
      isEmpty,
    );
  });
}
