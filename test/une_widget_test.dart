import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lebienheureux/services/une_widget.dart';

import 'fixtures.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  group('liens du widget', () {
    test('reconnaît un lien d’article', () {
      expect(
        UneWidget.articleId(
          Uri.parse('lebienheureux://article/2028?homeWidget'),
        ),
        2028,
      );
    });

    test('ignore les autres liens', () {
      expect(UneWidget.articleId(null), isNull);
      expect(
        UneWidget.articleId(Uri.parse('https://lebienheureux.be/article/1')),
        isNull,
      );
      expect(
        UneWidget.articleId(Uri.parse('lebienheureux://article/')),
        isNull,
      );
      expect(
        UneWidget.articleId(Uri.parse('lebienheureux://autre/12')),
        isNull,
      );
    });
  });

  Future<List<MethodCall>> launch(WidgetTester tester, {String? from}) async {
    final calls = <MethodCall>[];
    mockHomeWidget(launchedFrom: from, calls: calls);
    await lancer(
      tester,
      client: fakeWordPress(
        [
          [
            wpPost(id: 1, title: 'Premier article'),
            wpPost(id: 2, title: 'Second article'),
          ],
        ],
        extra: [wpPost(id: 77, title: 'Un article plus ancien')],
      ),
    );
    return calls;
  }

  testWidgets('la nouvelle une met le widget à jour', (tester) async {
    final calls = await launch(tester);

    final updates = [
      for (final c in calls)
        if (c.method == 'updateWidget' && c.arguments['ios'] == 'UneWidget') c,
    ];
    expect(updates, hasLength(1));
    expect(updates.single.arguments['ios'], 'UneWidget');
    expect(
      updates.single.arguments['qualifiedAndroidName'],
      'be.lebienheureux.lebienheureux.UneWidgetProvider',
    );
  });

  testWidgets('un toucher sur le widget ouvre l’article', (tester) async {
    await launch(tester, from: 'lebienheureux://article/2?homeWidget');

    expect(find.byTooltip('Écouter l’article'), findsOneWidget);
    expect(find.text('Journal'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('feuilleter le numéro')), findsNothing);
    expect(find.text('Second article'), findsOneWidget);
  });

  testWidgets('un article absent de la une est chargé à la demande', (
    tester,
  ) async {
    await launch(tester, from: 'lebienheureux://article/77?homeWidget');

    expect(find.byTooltip('Écouter l’article'), findsOneWidget);
    expect(find.text('Journal'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('feuilleter le numéro')), findsNothing);
    expect(find.text('Un article plus ancien'), findsOneWidget);
  });
}
