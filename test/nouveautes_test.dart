import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lebienheureux/services/local_store.dart';
import 'package:lebienheureux/state/memoire.dart';
import 'package:lebienheureux/widgets/journal_bits.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));
  setUp(mockHomeWidget);

  group('suivi des visites et fraîcheur', () {
    test(
      'retient la visite précédente après trente minutes d’absence',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = LocalStore(await SharedPreferences.getInstance());
        var heure = DateTime(2027, 1, 1, 14, 0);
        final memoire = Memoire(store, maintenant: () => heure);

        memoire.noterVisite();
        expect(memoire.derniereVisite, isNull);

        // Retour rapide : la référence ne bouge pas.
        heure = DateTime(2027, 1, 1, 14, 15);
        memoire.noterVisite();
        expect(memoire.derniereVisite, isNull);

        // Retour après plus de 30 minutes : 14 h 15 devient la dernière visite.
        heure = DateTime(2027, 1, 1, 16, 0);
        memoire.noterVisite();
        expect(memoire.derniereVisite, DateTime(2027, 1, 1, 14, 15));

        final frais = article(1, date: DateTime(2027, 1, 1, 15, 30));
        final ancien = article(2, date: DateTime(2027, 1, 1, 10, 0));
        expect(memoire.estNouveau(frais), isTrue);
        expect(memoire.estNouveau(ancien), isFalse);
        expect(memoire.pastille(frais, heure), 'NOUVEAU · 15 H 30');
        expect(memoire.pastille(ancien, heure), isNull);

        // Une fois lu, la pastille disparaît.
        memoire.ouvrir(frais);
        expect(memoire.pastille(frais, heure), isNull);
        expect(memoire.estNouveauNonLu(frais), isFalse);
      },
    );
  });

  group('dans Le Journal', () {
    final maintenant = DateTime(2027, 1, 1, 19, 0);

    testWidgets(
      'signale les nouveaux articles, « Vous en étiez là » et les articles lus',
      (t) async {
        final visiteAvant = DateTime(2027, 1, 1, 15, 0);
        await lancer(
          t,
          taille: const Size(390, 2200),
          telephone: faux(maintenant: maintenant),
          reglages: {
            'accueil_fait': true,
            'memoire': jsonEncode({
              'lectures': const <Object>[],
              'jours': const <String>[],
              'suites': const <int>[],
              'vuLe': visiteAvant.toUtc().toIso8601String(),
            }),
          },
          client: fakeWordPress([
            [
              wpPost(
                id: 1,
                title: 'Tout juste paru',
                imageUrl: 'https://exemple.be/1',
                date: DateTime(2027, 1, 1, 18, 25).toUtc(),
              ),
              wpPost(
                id: 2,
                title: 'Paru cet après-midi',
                imageUrl: 'https://exemple.be/2',
                date: DateTime(2027, 1, 1, 15, 30).toUtc(),
              ),
              wpPost(
                id: 3,
                title: 'Déjà là ce matin',
                imageUrl: 'https://exemple.be/3',
                date: DateTime(2027, 1, 1, 9, 0).toUtc(),
              ),
            ],
          ]),
        );

        await t.tap(find.text('Le Journal'));
        await t.pumpAndSettle();

        // Première photo toujours visible sans défiler.
        expect(t.getTopLeft(find.byType(ArticleImage).first).dy, lessThan(200));
        expect(find.text('NOUVEAU · 18 H 25'), findsOneWidget);
        expect(find.text('NOUVEAU'), findsOneWidget);
        expect(
          find.text('2 nouveaux articles depuis votre dernière visite'),
          findsOneWidget,
        );
        expect(find.text('VOUS EN ÉTIEZ LÀ'), findsOneWidget);

        // Le repère est entre le deuxième et le troisième article.
        expect(
          t.getTopLeft(find.text('VOUS EN ÉTIEZ LÀ')).dy,
          greaterThan(t.getTopLeft(find.text('Paru cet après-midi')).dy),
        );
        expect(
          t.getTopLeft(find.text('VOUS EN ÉTIEZ LÀ')).dy,
          lessThan(t.getTopLeft(find.text('Déjà là ce matin')).dy),
        );

        // Ouvrir le premier article fait disparaître sa pastille et le marque lu.
        await t.tap(find.text('Tout juste paru'));
        await t.pumpAndSettle();
        await t.tap(find.byTooltip('Retour'));
        await t.pumpAndSettle();

        expect(find.text('NOUVEAU · 18 H 25'), findsNothing);
        expect(
          find.text('1 nouvel article depuis votre dernière visite'),
          findsOneWidget,
        );
        expect(
          find.textContaining('•  LU', findRichText: true),
          findsOneWidget,
        );

        // Lire le second complète la visite.
        await t.tap(find.text('Paru cet après-midi'));
        await t.pumpAndSettle();
        await t.tap(find.byTooltip('Retour'));
        await t.pumpAndSettle();

        expect(
          find.text(
            'Vous avez tout lu depuis votre dernière visite. Bonne pause\u00a0!',
          ),
          findsOneWidget,
        );
      },
    );
  });
}
