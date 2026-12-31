import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lebienheureux/services/local_store.dart';
import 'package:lebienheureux/services/wp_api.dart';
import 'package:lebienheureux/state/a_faire_controller.dart';
import 'package:lebienheureux/state/reglages.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await chargerPolices();
  });

  var maintenant = DateTime(2026, 12, 30, 12);
  late SharedPreferences prefs;
  setUp(() async {
    maintenant = DateTime(2026, 12, 30, 12);
    SharedPreferences.setMockInitialValues({
      'appareils': ['wordpress'],
    });
    prefs = await SharedPreferences.getInstance();
  });

  /// Sept pages d'index, une semaine chacune. La seule faille WordPress est
  /// tout au bout.
  final pages = [
    for (var p = 0; p < 7; p++)
      [
        for (var i = 0; i < 3; i++)
          wpPost(
            id: 100 * (p + 1) + i,
            title: p == 6 && i == 0
                ? 'Une faille critique dans WordPress, à corriger'
                : 'Un titre sans histoire',
            date: DateTime.utc(2026, 12, 29 - 8 * p, 12 - i),
          ),
      ],
  ];

  /// Le site, coupé à partir de la page [coupure] ; les pages demandées sont
  /// notées dans [lues].
  WpApi site(List<int> lues, {int coupure = 99}) {
    final faux = fakeWordPress(pages);
    return WpApi(
      client: MockClient((r) async {
        final page = int.parse(r.url.queryParameters['page'] ?? '0');
        if (page >= coupure) throw const SocketException('tunnel');
        if (page > 0) lues.add(page);
        return http.Response.fromStream(
          await faux.send(http.Request(r.method, r.url)),
        );
      }),
    );
  }

  AFaireController creer(WpApi api) {
    final c = AFaireController(
      api,
      LocalStore(prefs),
      Reglages(prefs),
      maintenant: () => maintenant,
    );
    addTearDown(c.dispose);
    return c;
  }

  test('l’index remonte à deux mois, pas à deux pages', () async {
    final lues = <int>[];
    final c = creer(site(lues));
    await c.rafraichir();
    expect(lues, [1, 2, 3, 4, 5, 6, 7]);
    expect(c.concernes.single.article.id, 700);
    expect(c.incompletDepuis, isNull);

    // Une heure après, la première page suffit ; le lendemain, tout se relit.
    lues.clear();
    maintenant = maintenant.add(const Duration(hours: 1));
    await c.rafraichir();
    expect(lues, [1]);
    expect(c.concernes.single.article.id, 700);
    expect(c.incompletDepuis, isNull);
    lues.clear();
    maintenant = maintenant.add(const Duration(days: 1));
    await c.rafraichir();
    expect(lues, hasLength(7));
  });

  test('coupé en route, il dit jusqu’où il est remonté', () async {
    final c = creer(site([], coupure: 3));
    await c.rafraichir();
    expect(c.concernes, isEmpty);
    expect(c.aUnIndex, isTrue);
    expect(c.incompletDepuis, DateTime.utc(2026, 12, 21, 10));

    // Le réseau revient : on n'attend pas une demi-heure.
    final suite = creer(site([]));
    expect(suite.incompletDepuis, isNotNull);
    await suite.rafraichir();
    expect(suite.incompletDepuis, isNull);
    expect(suite.concernes, hasLength(1));

    // Une panne ne fait rien oublier.
    maintenant = maintenant.add(const Duration(days: 2));
    final panne = creer(site([], coupure: 2));
    await panne.rafraichir();
    expect(panne.concernes, hasLength(1));
  });

  for (final (nom, coupure, message) in [
    ('sans réseau', 1, 'Les articles n’arrivent pas'),
    ('en partie', 3, 'Aucun article paru depuis le 21 décembre'),
  ]) {
    testWidgets('$nom, l’écran ne promet pas deux mois', (t) async {
      mockHomeWidget();
      await lancer(
        t,
        client: MockClient((r) async {
          final page = int.parse(r.url.queryParameters['page'] ?? '0');
          final index = r.url.queryParameters.containsKey('_fields');
          if (index && page >= coupure) throw const SocketException('tunnel');
          return http.Response.fromStream(
            await fakeWordPress(pages).send(http.Request(r.method, r.url)),
          );
        }),
        telephone: faux(maintenant: maintenant),
        reglages: const {
          'accueil_fait': true,
          'appareils': ['wordpress'],
        },
      );
      await t.tap(find.text('À faire').last);
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.textContaining(message),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.textContaining('deux derniers mois'), findsNothing);
    });
  }
}
