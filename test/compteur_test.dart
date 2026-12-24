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
        ..ecoute(voixDuJournal: true);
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

    test('un serveur en panne ne dérange pas le lecteur', () async {
      (await compteur(MockClient((_) => throw http.ClientException('coupé'))))
          .ouvrir();
      await pumpEventQueue();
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
