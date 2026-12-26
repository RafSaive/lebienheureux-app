import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lebienheureux/screens/article_reader.dart';
import 'package:lebienheureux/services/liens.dart';

import 'fixtures.dart';

void main() {
  const articles = 'https://lebienheureux.be/2026/10';
  final dehors = <String>[];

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
              dehors.add((appel.arguments as Map)['url'] as String);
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
    expect(find.byType(ArticleReader), findsOne);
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
}
