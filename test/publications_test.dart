import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lebienheureux/avis/avertisseur.dart';
import 'package:lebienheureux/avis/en_fond.dart';
import 'package:lebienheureux/screens/une_view.dart';
import 'package:lebienheureux/services/local_store.dart';
import 'package:lebienheureux/services/wp_api.dart';
import 'package:lebienheureux/state/reglages.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

/// L'app lancée en touchant une notification.
class _Touche extends AvertisseurFactice {
  _Touche(this.lien);
  final String lien;
  @override
  Future<Uri?> lienDeLancement() async => Uri.parse(lien);
}

/// « Chaque nouvel article », de l'app ouverte à la notification touchée.
void main() {
  final messager =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  setUpAll(() => initializeDateFormatting('fr_FR'));

  final midi = DateTime(2026, 12, 24, 12);
  late List<Map<Object?, Object?>> montrees;
  late List<Uri> demandes;

  setUp(() {
    mockHomeWidget();
    montrees = [];
    demandes = [];
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    messager.setMockMethodCallHandler(
      const MethodChannel('dexterous.com/flutter/local_notifications'),
      (appel) async {
        if (appel.method == 'show') montrees.add(appel.arguments as Map);
        return true;
      },
    );
  });

  /// Le site, avec les articles [ids], du plus récent au plus ancien.
  WpApi site(List<int> ids) => WpApi(
    client: fakeWordPress([
      [
        for (final (i, id) in ids.indexed)
          wpPost(
            id: id,
            title: 'Article $id',
            date: midi.subtract(Duration(minutes: 10 * (i + 1))),
          ),
      ],
    ], requests: demandes),
  );

  Future<List<Object?>> verifier(
    SharedPreferences prefs,
    List<int> ids, {
    DateTime? quand,
  }) async {
    montrees.clear();
    await AvertisseurTelephone(maintenant: () => quand ?? midi)
        .verifier(site(ids), LocalStore(prefs), Reglages(prefs));
    return [for (final n in montrees) n['body']];
  }

  Future<SharedPreferences> prefs(Map<String, Object> valeurs) {
    SharedPreferences.setMockInitialValues(valeurs);
    return SharedPreferences.getInstance();
  }

  test('sans accord, le site n’est même pas consulté', () async {
    expect(await verifier(await prefs({}), [3, 2, 1]), isEmpty);
    expect(demandes, isEmpty);
  });

  test('la nuit non plus, et rien ne se perd', () async {
    final p = await prefs({'avis_publications': true});
    await verifier(p, [2, 1]);
    demandes.clear();
    final minuit = DateTime(2026, 12, 25);
    expect(await verifier(p, [3, 2, 1], quand: minuit), isEmpty);
    expect(demandes, isEmpty);
    final matin = DateTime(2026, 12, 25, 7, 5);
    expect(await verifier(p, [3, 2, 1], quand: matin), ['Article 3']);
  });

  test('un article s’annonce une seule fois, sans bruit', () async {
    final p = await prefs({'avis_publications': true});
    // Premier passage : on prend ses repères.
    expect(await verifier(p, [2, 1]), isEmpty);
    expect(await verifier(p, [3, 2, 1]), ['Article 3']);
    expect(montrees.single['payload'], 'lebienheureux://article/3');
    final canal = montrees.single['platformSpecifics'] as Map;
    expect(canal['channelId'], 'publications');
    expect(canal['playSound'], isFalse);
    expect(canal['enableVibration'], isFalse);
    expect(await verifier(p, [3, 2, 1]), isEmpty);
  });

  test('les widgets ne se rechargent pas tous les quarts d’heure', () async {
    final store = LocalStore(await prefs({}));
    expect(widgetsPerimes(store, midi), isTrue);
    await store.ecrire('widgets_le', midi.toIso8601String());
    bool apres(Duration d) => widgetsPerimes(store, midi.add(d));
    expect(apres(const Duration(minutes: 15)), isFalse);
    expect(apres(const Duration(hours: 3)), isTrue);
  });

  test('l’épisode d’un dossier suivi ne s’annonce pas deux fois', () async {
    final p = await prefs({
      'avis_publications': true,
      'avis_dossiers': true,
      'dossiers_suivis': ['1'],
    });
    await verifier(p, [1]);
    expect(await verifier(p, [3, 2, 1]), ['Article 3', 'Article 2']);
    expect(
      [for (final n in montrees) n['title']],
      [startsWith('📂'), '📰 Nouvel article'],
    );
  });

  testWidgets('ce que l’app vient de montrer ne s’annonce pas', (t) async {
    final p = await lancer(
      t,
      client: fakeWordPress([
        [
          for (final id in [3, 2, 1]) wpPost(id: id, title: 'Article $id'),
        ],
      ]),
      telephone: faux(maintenant: midi),
    );
    await p.setBool('avis_publications', true);
    expect(await t.runAsync(() => verifier(p, [4, 3, 2, 1])), ['Article 4']);
  });

  testWidgets('la notification de plusieurs articles ouvre le journal', (
    t,
  ) async {
    await lancer(
      t,
      client: fakeWordPress([
        [wpPost(id: 1)],
      ]),
      telephone: faux(
        maintenant: midi,
        avertisseur: _Touche('lebienheureux://journal'),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(UneView), findsOneWidget);
  });
}
