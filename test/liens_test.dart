import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lebienheureux/screens/article_reader.dart';
import 'package:lebienheureux/screens/home_shell.dart';
import 'package:lebienheureux/screens/labo_screen.dart';
import 'package:lebienheureux/screens/page_screen.dart';
import 'package:lebienheureux/screens/reglages_screen.dart';
import 'package:lebienheureux/services/liens.dart';

import 'fixtures.dart';

void main() {
  const articles = 'https://lebienheureux.be/2026/10';
  final dehors = <String>[];

  /// Vrai si le dernier lien s'est ouvert dans l'app, faux si c'est dans le
  /// navigateur du téléphone.
  bool? dansLApp;

  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await chargerPolices();
  });
  setUp(() {
    mockHomeWidget();
    dehors.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/url_launcher'),
          (appel) async {
            if (appel.method == 'launch') {
              final demande = appel.arguments as Map;
              dehors.add(demande['url'] as String);
              dansLApp = demande['useSafariVC'] as bool;
            }
            return true;
          },
        );
  });

  Future<void> lireLeSondage(WidgetTester t) async {
    await lancer(
      t,
      client: fakeWordPress([
        [
          wpPost(
            id: 1,
            title: 'Le sondage',
            content:
                '<p><a href="$articles/article-1/#sondage">Voter ici</a></p>'
                '<p><a href="https://lebienheureux.be/?p=1#sondage">Donner mon '
                'avis</a></p>',
          ),
          wpPost(id: 2, title: 'La suite', content: '<p>Le résultat.</p>'),
        ],
      ]),
      telephone: faux(),
      reglages: const {'accueil_fait': true},
    );
    await t.tap(find.text('Le sondage').hitTestable().first);
    await t.pumpAndSettle();
  }

  Future<void> suivre(WidgetTester t, String lien) async {
    final texte = find.textContaining(lien, findRichText: true);
    await t.ensureVisible(texte.first);
    await t.pumpAndSettle();
    await t.tapOnText(find.textRange.ofSubstring(lien));
    await t.pumpAndSettle();
  }

  testWidgets('un article qui renvoie à lui-même ouvre la page du site', (
    t,
  ) async {
    await lireLeSondage(t);
    await suivre(t, 'Voter ici');
    expect(dehors, ['$articles/article-1/#sondage']);
    expect(dansLApp, isTrue);
    expect(find.byType(ArticleReader), findsOne);
  });

  testWidgets('un lien apporté au Labo part dans le vrai navigateur', (
    t,
  ) async {
    await lancer(
      t,
      client: fakeWordPress([
        [wpPost(id: 1, title: 'La une')],
      ]),
    );
    ouvrirLabo(
      t.element(find.byType(HomeShell)),
      OutilLabo.lien,
      texte: 'https://exemple.be/?utm_source=x',
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Ouvrir'));
    await t.pumpAndSettle();
    await t.tap(find.text('Ouvrir'));
    await t.pumpAndSettle();
    expect(dehors, ['https://exemple.be/']);
    expect(dansLApp, isFalse);
  });

  testWidgets('la vie privée se trouve dans les réglages', (t) async {
    await lancer(
      t,
      client: fakeWordPress([
        [wpPost(id: 1, title: 'La une')],
      ]),
    );
    unawaited(
      Navigator.of(
        t.element(find.byType(HomeShell)),
      ).push(MaterialPageRoute<void>(builder: (_) => const ReglagesScreen())),
    );
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('Vie privée'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Vie privée'));
    await t.pumpAndSettle();
    final page = t.widget<PageScreen>(find.byType(PageScreen));
    expect(page.slug, 'mentions-legales');
  });

  testWidgets('une adresse en ?p= aussi', (t) async {
    await lireLeSondage(t);
    await suivre(t, 'Donner mon avis');
    expect(dehors, ['https://lebienheureux.be/?p=1#sondage']);
  });

  test('l’app ne s’approprie que ce qu’elle sait montrer', () {
    CibleInterne? lire(String url) => CibleInterne.lire(Uri.parse(url));
    expect(lire('$articles/article-2/')?.article, 'article-2');
    expect(lire('https://lebienheureux.be/?p=1#sondage'), isNull);
    expect(lire('https://exemple.be/2026/10/article-2/'), isNull);
  });

  group('cest.lu', () {
    final partages = <Map<Object?, Object?>>[];

    Future<void> lireLePremier(WidgetTester t) async {
      partages.clear();
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/share'),
        (appel) async {
          partages.add(appel.arguments as Map<Object?, Object?>);
          return 'ok';
        },
      );
      await lancer(
        t,
        client: fakeWordPress(
          [
            [
              wpPost(
                id: 6701,
                title: 'Le premier',
                content:
                    '<p><a href="https://cest.lu/6702">Le court</a></p>'
                    '<p><a href="https://www.cest.lu/12/">Un ancien</a></p>'
                    '<p><a href="https://cest.lu/6701">Lui-même</a></p>'
                    '<p><a href="https://cest.lu/999">Une image</a></p>'
                    '<p><a href="https://cest.lu">Le journal</a></p>',
              ),
              wpPost(id: 6702, title: 'La suite', content: '<p>Ici.</p>'),
            ],
          ],
          extra: [wpPost(id: 12, title: 'Archive', content: '<p>Jadis.</p>')],
        ),
      );
      await t.tap(find.text('Le premier').hitTestable().first);
      await t.pumpAndSettle();
    }

    testWidgets('un lien court ouvre l’article dans l’app', (t) async {
      await lireLePremier(t);
      await suivre(t, 'Le court');
      expect(find.text('Ici.', findRichText: true), findsOne);
      await t.tap(find.byTooltip('Retour'));
      await t.pumpAndSettle();
      await suivre(t, 'Un ancien');
      expect(find.text('Jadis.', findRichText: true), findsOne);
      expect(dehors, isEmpty);
    });

    testWidgets('ce qui n’est pas un autre article part dans la page web', (
      t,
    ) async {
      await lireLePremier(t);
      await suivre(t, 'Lui-même');
      await suivre(t, 'Une image');
      await suivre(t, 'Le journal');
      expect(dehors, [
        'https://cest.lu/6701',
        'https://cest.lu/999',
        'https://cest.lu',
      ]);
    });

    testWidgets(
      'envoyer l’article joint son adresse courte et le nom du journal',
      (t) async {
        await lireLePremier(t);
        const message =
            'Lu sur Le Bien Heureux\u00a0: Le premier\nhttps://cest.lu/6701';
        await t.tap(find.byTooltip('Cet article'));
        await t.pumpAndSettle();
        await t.tap(find.text('Partager'));
        await t.pumpAndSettle();
        expect(partages.single['text'], message);

        final bouton = find.text('Envoyer l’article');
        await t.scrollUntilVisible(
          bouton,
          250,
          scrollable: find.byType(Scrollable).last,
        );
        await t.pumpAndSettle();
        expect(find.text('cest.lu/6701'), findsOne);
        await t.tap(bouton);
        await t.pumpAndSettle();
        expect(partages.last['text'], message);
        expect(partages, hasLength(2));
      },
    );
  });
}
