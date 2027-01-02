import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lebienheureux/config.dart';
import 'package:lebienheureux/services/compteur.dart';
import 'package:lebienheureux/services/local_store.dart';
import 'package:lebienheureux/state/reglages.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await chargerPolices();
  });

  /// Un Umami qui note ce qu'il reçoit.
  (List<http.Request>, http.Client) umami() {
    final recus = <http.Request>[];
    return (
      recus,
      MockClient((r) async {
        recus.add(r);
        return http.Response('{}', 200);
      }),
    );
  }

  Map<String, dynamic> unite(http.Request r) =>
      (jsonDecode(r.body) as Map)['payload'] as Map<String, dynamic>;
  List<String> noms(List<http.Request> recus) => [
    for (final r in recus) '${unite(r)['name'] ?? unite(r)['url']}',
  ];

  group('le compteur', () {
    var maintenant = DateTime(2026, 12, 24, 12);
    late SharedPreferences prefs;

    Future<Compteur> compteur(
      http.Client client, {
      Map<String, Object>? valeurs = const {'accueil_fait': true},
      TargetPlatform systeme = TargetPlatform.iOS,
    }) async {
      if (valeurs != null) {
        SharedPreferences.setMockInitialValues(valeurs);
        prefs = await SharedPreferences.getInstance();
      }
      return Compteur(
        reglages: Reglages(prefs),
        store: LocalStore(prefs),
        client: client,
        maintenant: () => maintenant,
        systeme: systeme,
        version: () async => '1.1.0',
      );
    }

    test(
      'une semaine et un mois ne comptent qu’une fois par téléphone',
      () async {
        maintenant = DateTime(2026, 12, 24, 12);
        final (recus, client) = umami();
        (await compteur(client)).ouvrir();
        await pumpEventQueue();
        expect(noms(recus), ['app-ouverte', 'app-semaine', 'app-mois']);
        expect(unite(recus[1])['data'], {
          'depuis': 'moins d’une semaine',
          'grand confort': 'non',
          'notifications': 'non',
        });

        recus.clear();
        maintenant = DateTime(2026, 12, 27, 23); // dimanche
        (await compteur(client, valeurs: null)).ouvrir();
        await pumpEventQueue();
        expect(noms(recus), ['app-ouverte']);

        recus.clear();
        maintenant = DateTime(2027, 1, 1, 8); // vendredi, nouveau mois
        (await compteur(client, valeurs: null)).ouvrir();
        await pumpEventQueue();
        expect(noms(recus), ['app-ouverte', 'app-semaine', 'app-mois']);
        expect((unite(recus[1])['data'] as Map)['depuis'], 'moins d’un mois');
      },
    );

    test('un aller-retour rapide n’est pas une nouvelle ouverture', () async {
      maintenant = DateTime(2026, 12, 24, 12);
      final (recus, client) = umami();
      final c = await compteur(client)
        ..ouvrir()
        ..quitter();
      maintenant = maintenant.add(const Duration(minutes: 5));
      c.ouvrir();
      await pumpEventQueue();
      expect(noms(recus).where((n) => n == 'app-ouverte'), hasLength(1));
      c.quitter();
      maintenant = maintenant.add(const Duration(hours: 1));
      c.ouvrir();
      await pumpEventQueue();
      expect(noms(recus).where((n) => n == 'app-ouverte'), hasLength(2));
    });

    test('rien ne part avant l’accueil, ni une fois coupé', () async {
      final (recus, client) = umami();
      (await compteur(client, valeurs: const {}))
        ..ouvrir()
        ..ecran('pause')
        ..article(article(1));
      (await compteur(
          client,
          valeurs: const {'accueil_fait': true, 'compter': false},
        ))
        ..ouvrir()
        ..pauseFinie(5, [1, 2])
        ..ecoute(article(1), voix: 'Julie');
      await pumpEventQueue();
      expect(recus, isEmpty);
    });

    test('un article compte à la même adresse que sur le site', () async {
      final (recus, client) = umami();
      (await compteur(client)).article(article(7, titre: 'Bonjour'));
      (await compteur(
        client,
        systeme: TargetPlatform.android,
      )).article(article(7));
      await pumpEventQueue();
      expect(recus.first.url, Uri.parse(AppConfig.compteurUrl));
      expect(unite(recus.first), {
        'website': AppConfig.compteurSite,
        'hostname': 'app.lebienheureux.be',
        'tag': 'app-iphone',
        'url': '/2026/12/article-7/',
        'title': 'Bonjour',
      });
      expect(unite(recus.last)['tag'], 'app-android');
      // Umami écarte les robots, et « App/1.0 » en a l'air.
      expect(recus.first.headers['User-Agent'], startsWith('Mozilla/5.0 ('));
      expect(
        recus.first.headers['User-Agent'],
        endsWith('LeBienHeureux/1.1.0'),
      );
    });

    test(
      'une pause finie compte une fois, même après un redémarrage',
      () async {
        final (recus, client) = umami();
        (await compteur(client))
          ..pauseFinie(5, [1, 2])
          ..pauseFinie(5, [1, 2]);
        (await compteur(client, valeurs: null)).pauseFinie(5, [1, 2]);
        await pumpEventQueue();
        expect(noms(recus), ['pause-finie']);
      },
    );

    test('le temps passé part en quittant l’app', () async {
      maintenant = DateTime(2026, 12, 24, 12);
      final (recus, client) = umami();
      final c = await compteur(client)
        ..ouvrir();
      maintenant = maintenant.add(const Duration(seconds: 95));
      c.quitter();
      await pumpEventQueue();
      expect(unite(recus.first)['data'], {'version': '1.1.0'});
      expect(unite(recus.last)['name'], 'temps-app');
      expect(unite(recus.last)['data'], {
        'secondes': 95,
        'duree': 'de 30 s à 2 min',
      });

      // Le temps passé ailleurs ne compte pas.
      maintenant = maintenant.add(const Duration(minutes: 10));
      c.ouvrir();
      maintenant = maintenant.add(const Duration(seconds: 5));
      c.quitter();
      await pumpEventQueue();
      expect((unite(recus.last)['data'] as Map)['secondes'], 5);
    });

    test('lectures et écoutes portent l’adresse de l’article', () async {
      final (recus, client) = umami();
      final c = await compteur(client);
      expect(
        c.tempsDeLecture(article(7), const Duration(seconds: 2), 1),
        isFalse,
      );
      expect(
        c.tempsDeLecture(article(7), const Duration(seconds: 130), 0.8),
        isTrue,
      );
      c.finEcoute(
        article(7),
        const Duration(minutes: 6),
        terminee: true,
        voix: 'Julie',
      );
      await pumpEventQueue();
      expect(noms(recus), ['temps-de-lecture', 'temps-d-ecoute']);
      for (final r in recus) {
        expect(unite(r)['url'], '/2026/12/article-7/');
      }
      expect(unite(recus.first)['data'], {
        'secondes': 130,
        'duree': 'de 2 à 5 min',
        'profondeur': '75\u00a0%',
      });
      expect(unite(recus.last)['data'], {
        'secondes': 360,
        'duree': 'de 5 à 15 min',
        'terminee': 'oui',
        'voix': 'Julie',
      });
    });

    test('un serveur en panne ne dérange pas le lecteur', () async {
      (await compteur(MockClient((_) => throw http.ClientException('coupé'))))
          .ouvrir();
      await pumpEventQueue();
    });
  });

  group('dans l’app', () {
    final depart = DateTime(2026, 12, 24, 12, 32);
    late DateTime heure;
    late List<http.Request> recus;
    setUp(() {
      heure = depart;
      mockHomeWidget();
      PackageInfo.setMockInitialValues(
        appName: 'LBH',
        packageName: 'be.lebienheureux',
        version: '1.1.0',
        buildNumber: '4',
        buildSignature: '',
      );
    });

    Future<void> ouvrir(WidgetTester t) async {
      final (r, client) = umami();
      recus = r;
      await lancer(
        t,
        client: fakeWordPress([
          [
            for (var i = 1; i <= 3; i++)
              wpPost(
                id: i,
                title: 'Article $i',
                content: [for (var p = 0; p < 12; p++) minutesDeTexte(0.25)]
                    .join(),
                date: DateTime.utc(2026, 12, 24, 11 - i),
              ),
          ],
        ]),
        telephone: faux(horloge: () => heure, compteur: client),
      );
      recus.clear();
    }

    Map<String, dynamic>? evenement(String nom) =>
        recus.map(unite).where((u) => u['name'] == nom).lastOrNull;

    /// Descend jusqu'en bas, [pas] par écran, sans tirer au-delà pour ne pas
    /// déclencher le passage volontaire à l'article suivant.
    Future<void> lire(WidgetTester t, Duration pas) async {
      for (var i = 0; i < 14; i++) {
        heure = heure.add(pas);
        final vue = find.byType(CustomScrollView).last;
        final pos = t.widget<CustomScrollView>(vue).controller!.position;
        if (pos.extentAfter > 2) {
          await t.drag(vue, const Offset(0, -500));
          await t.pumpAndSettle();
        }
      }
    }

    testWidgets('un article lu jusqu’au bout, et le temps passé', (t) async {
      await ouvrir(t);
      await t.tap(find.text('Article 1'));
      await t.pumpAndSettle();
      expect(unite(recus.single)['url'], '/2026/10/article-1/');
      await lire(t, const Duration(seconds: 10));
      expect(evenement('article-lu')?['url'], '/2026/10/article-1/');

      // Le téléphone reste sur la table une heure : trois minutes comptent.
      heure = heure.add(const Duration(hours: 1));
      await t.tap(find.byTooltip('Retour').last);
      await t.pumpAndSettle();
      final d = evenement('temps-de-lecture')?['data'] as Map;
      expect(d['secondes'], inInclusiveRange(200, 320));
      expect(d['profondeur'], '100\u00a0%');
      expect(noms(recus).where((n) => n == 'article-lu'), hasLength(1));
    });

    testWidgets('filer d’un trait jusqu’en bas n’est pas lire', (t) async {
      await ouvrir(t);
      await t.tap(find.text('Article 1'));
      await t.pumpAndSettle();
      await lire(t, const Duration(milliseconds: 500));
      await t.tap(find.byTooltip('Retour').last);
      await t.pumpAndSettle();
      expect(evenement('article-lu'), isNull);
      expect((evenement('temps-de-lecture')?['data'] as Map)['secondes'], 7);
    });

    testWidgets('s’arrêter en route dit jusqu’où l’on est allé', (t) async {
      await ouvrir(t);
      await t.tap(find.text('Article 1'));
      await t.pumpAndSettle();
      heure = heure.add(const Duration(seconds: 40));
      await t.tap(find.byTooltip('Retour').last);
      await t.pumpAndSettle();
      final d = evenement('temps-de-lecture')?['data'] as Map;
      expect(d['secondes'], 40);
      expect(d['profondeur'], anyOf('0\u00a0%', '25\u00a0%'));
      expect(evenement('article-lu'), isNull);
    });

    testWidgets('la durée choisie et l’entrée vers le journal', (t) async {
      await ouvrir(t);
      await t.tap(find.text('5 min'));
      await t.tap(find.text('10 min'));
      await t.pumpAndSettle();
      await t.tap(find.text('Tout lire'));
      await t.pumpAndSettle();
      expect(noms(recus), ['pause-choisie', 'tout-le-journal', '/app/une']);
      expect(unite(recus.first)['data'], {'minutes': 10});
      expect(unite(recus[1])['data'], {'depuis': 'haut'});
    });

    testWidgets('une recherche compte, pas ses mots', (t) async {
      await ouvrir(t);
      await t.tap(find.byTooltip('Chercher dans le journal'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'mot secret');
      await t.pump(const Duration(seconds: 1));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Retour').last);
      await t.pumpAndSettle();
      expect(evenement('recherche')?['data'], {'trouve': 'oui'});
      expect(recus.map((r) => r.body).join(), isNot(contains('secret')));
    });
  });

  testWidgets('au premier lancement, on peut couper le compteur', (t) async {
    PackageInfo.setMockInitialValues(
      appName: 'LBH',
      packageName: 'be.lebienheureux',
      version: '1.1.0',
      buildNumber: '2',
      buildSignature: '',
    );
    mockHomeWidget();
    final site = fakeWordPress([
      [wpPost(id: 1, title: 'Un'), wpPost(id: 2, title: 'Deux')],
    ]);
    Future<List<String>> passerLAccueil({required bool couper}) async {
      final (recus, client) = umami();
      await t.pumpWidget(const SizedBox());
      final prefs = await lancer(
        t,
        client: site,
        telephone: faux(compteur: client),
        reglages: const {},
      );
      expect(recus, isEmpty);
      if (couper) {
        await t.tap(find.byType(Switch));
        await t.pumpAndSettle();
      }
      expect(prefs.getBool('compter') ?? true, !couper);
      await t.ensureVisible(find.text('Taille classique du journal'));
      await t.tap(find.text('Taille classique du journal'));
      await t.pumpAndSettle();
      for (final bouton in ['Suite', 'Suite', 'Suite', 'Ouvrir le journal']) {
        await t.tap(find.text(bouton));
        await t.pumpAndSettle();
      }
      await t.tap(find.text('Secours'));
      await t.pumpAndSettle();
      return noms(recus);
    }

    expect(await passerLAccueil(couper: true), isEmpty);
    expect(await passerLAccueil(couper: false), [
      'app-ouverte',
      'app-semaine',
      'app-mois',
      '/app/pause',
      '/app/secours',
    ]);
  });
}
