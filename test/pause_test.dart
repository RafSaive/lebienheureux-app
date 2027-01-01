import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lebienheureux/avis/en_fond.dart';
import 'package:lebienheureux/models/article.dart';
import 'package:lebienheureux/services/local_store.dart';
import 'package:lebienheureux/services/pause.dart';
import 'package:lebienheureux/services/petits_widgets.dart';
import 'package:lebienheureux/services/wp_api.dart';
import 'package:lebienheureux/state/horloge.dart';
import 'package:lebienheureux/state/memoire.dart';
import 'package:lebienheureux/state/reglages.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));
  final matin = DateTime(2026, 12, 24, 8);

  group('Composer une pause', () {
    final recents = [
      for (var i = 1; i <= 6; i++)
        article(
          i,
          contenu: minutesDeTexte(2),
          date: matin.subtract(Duration(hours: i)),
        ),
    ];
    List<int> ids(Pause p) => [for (final a in p.articles) a.id];

    test('elle tient dans le temps demandé', () {
      for (final minutes in Pause.choix) {
        final p = composerPause(
          minutes: minutes,
          recents: recents,
          maintenant: matin,
        );
        expect(p.duree, lessThanOrEqualTo(minutes * 1.2 + 0.5));
        expect(p.articles, isNotEmpty);
      }
    });

    test('la une d’abord, puis ce qui vous concerne, puis le récent', () {
      final p = composerPause(
        minutes: 5,
        recents: [
          ...recents.take(4),
          article(
            9,
            contenu: minutesDeTexte(3),
            date: matin.subtract(const Duration(hours: 20)),
            uneFin: matin.add(const Duration(hours: 4)),
          ),
        ],
        maintenant: matin,
        concerne: (a) => a.id == 3,
      );
      expect(ids(p), [9, 3]);
    });

    test('ni déjà ouverts, ni trop vieux', () {
      final p = composerPause(
        minutes: 10,
        recents: [
          ...recents.take(2),
          article(7, date: matin.subtract(const Duration(days: 3))),
        ],
        maintenant: matin,
        ouverts: {1},
      );
      expect(ids(p), [2]);
    });

    test('le bric-à-brac attend 21 h', () {
      final soir = DateTime(2026, 12, 24, 22);
      final bric = article(
        8,
        titre: 'Il est 21h, le bric-à-brac du 24 décembre',
        contenu: minutesDeTexte(2),
        date: DateTime(2026, 12, 24, 21),
      );
      expect(
        ids(
          composerPause(
            minutes: 2,
            recents: [bric, recents.first],
            maintenant: soir,
          ),
        ).first,
        8,
      );
      expect(
        ids(
          composerPause(
            minutes: 10,
            recents: [recents.first, bric],
            maintenant: DateTime(2026, 12, 25, 8),
          ),
        ),
        isNot(contains(8)),
      );
    });

    test('le bric-à-brac de la veille ne remplace pas celui du soir', () {
      Article bric(int id, int jour, double minutes) => article(
        id,
        titre: 'Il est 21h, le bric-à-brac du $jour décembre',
        contenu: minutesDeTexte(minutes),
        date: DateTime(2026, 12, jour, 21),
      );
      // Celui du 24 est trop long pour deux minutes : celui du 23 reste caché.
      final choix = ids(
        composerPause(
          minutes: 2,
          recents: [bric(8, 24, 9), bric(7, 23, 2), recents.first],
          maintenant: DateTime(2026, 12, 24, 23),
        ),
      );
      expect(choix, isNot(contains(7)));
      // Après minuit, celui de 21 h est toujours celui du soir.
      expect(
        ids(
          composerPause(
            minutes: 2,
            recents: [bric(8, 24, 2), recents.first],
            maintenant: DateTime(2026, 12, 25, 2),
          ),
        ).first,
        8,
      );
    });

    test('le widget l’annonce en toutes lettres', () {
      expect(
        Pause(
          minutes: 5,
          articles: [
            article(1, contenu: minutesDeTexte(2)),
            article(2, contenu: minutesDeTexte(3)),
          ],
        ).annonce,
        'Deux articles, cinq minutes',
      );
      expect(
        Pause(minutes: 2, articles: [article(1)]).annonce,
        'Un article, une minute',
      );
      expect(
        const Pause(minutes: 5, articles: []).annonce,
        'Tout est lu. Bonne pause.',
      );
    });
  });

  group('La mémoire de lecture', () {
    late LocalStore store;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      store = LocalStore(await SharedPreferences.getInstance());
    });

    const edit =
        '<p><strong>EDIT 1 · 24 déc. à 18:00</strong> : le prix '
        'change.</p>';

    Future<Memoire> relire(String contenuDuSite) async {
      final memoire = Memoire(store, maintenant: () => matin)
        ..ouvrir(
          article(1, date: DateTime.utc(2026, 12, 23), contenu: '<p>Vu.</p>'),
        );
      await memoire.verifier(
        WpApi(
          client: fakeWordPress([
            [
              wpPost(
                id: 1,
                content: contenuDuSite,
                date: DateTime.utc(2026, 12, 23),
                modified: DateTime.utc(2026, 12, 24),
              ),
            ],
          ]),
        ),
        const [],
      );
      return memoire;
    }

    test(
      '« Vous l’aviez lu, il a changé » pour un EDIT, une seule fois',
      () async {
        final memoire = await relire('$edit<p>Vu.</p>');
        final c = memoire.changements.single;
        expect(c.edit?.texte, 'le prix change.');
        memoire.noter(c);
        expect(memoire.changements, isEmpty);
        expect((await relire('$edit<p>Vu.</p>')).changements, isEmpty);
      },
    );

    test('une coquille corrigée ne dérange personne', () async {
      expect((await relire('<p>Vu !</p>')).changements, isEmpty);
    });

    group('le site n’apprend pas ce qu’on a lu', () {
      /// Quarante articles, tous retouchés depuis, du 40 au 1.
      final site = [
        [
          for (var i = 1; i <= 40; i++)
            wpPost(
              id: 6000 + i,
              content: '$edit<p>Vu.</p>',
              date: DateTime.utc(2026, 12, 20),
              modified: DateTime.utc(2026, 12, 23, 0, i),
            ),
        ],
      ];
      late List<Uri> demandes;
      Future<Memoire> lire(List<int> ids) async {
        SharedPreferences.setMockInitialValues({});
        final memoire = Memoire(
          LocalStore(await SharedPreferences.getInstance()),
          maintenant: () => matin,
        );
        for (final id in ids) {
          memoire.ouvrir(article(id, date: DateTime.utc(2026, 12, 20)));
        }
        demandes = [];
        await memoire.verifier(
          WpApi(client: fakeWordPress(site, requests: demandes)),
          const [],
        );
        return memoire;
      }

      test('deux lecteurs, les mêmes demandes', () async {
        final un = await lire([6001, 6039]);
        expect(un.changements.map((c) => c.article.id), [6039, 6001]);
        final siennes = demandes;
        final autre = await lire([6012, 6033, 6040]);
        expect(autre.changements, hasLength(3));
        expect(demandes, siennes);
        // La liste, puis deux pages de vingt articles.
        expect(demandes, hasLength(3));
        for (final uri in demandes) {
          expect(uri.toString(), isNot(contains('60')));
          expect(uri.queryParameters, isNot(contains('include')));
        }
      });

      test('ce qu’on sait déjà ne se retélécharge pas', () async {
        final memoire = await lire([6039]);
        final api = WpApi(client: fakeWordPress(site, requests: demandes));
        demandes.clear();
        await memoire.verifier(api, const []);
        expect(memoire.changements, hasLength(1));
        // Rien que la liste, et depuis la veille seulement.
        expect(
          demandes.single.queryParameters['modified_after'],
          '2026-12-23T00:00:00',
        );
      });
    });

    test('une suite se signale aussi', () async {
      final memoire = Memoire(store, maintenant: () => matin)
        ..ouvrir(article(1));
      await memoire.verifier(WpApi(client: fakeWordPress(const [[]])), [
        article(
          2,
          titre: 'Mise à jour : la panne est finie',
          contenu:
              '<p><a href="https://lebienheureux.be/2026/12/article-1/">Hier'
              '</a></p>',
          date: matin.add(const Duration(hours: 1)),
        ),
      ]);
      expect(memoire.changements.single.estUneSuite, isTrue);
    });

    test('tout oublier efface aussi l’heure des visites', () {
      var heure = matin;
      final memoire = Memoire(store, maintenant: () => heure)..noterVisite();
      heure = heure.add(const Duration(hours: 2));
      memoire.noterVisite();
      expect(memoire.derniereVisite, matin);
      memoire.oublier();
      expect(memoire.derniereVisite, isNull);
      expect(Memoire(store).derniereVisite, isNull);
    });

    test('tout oublier garde le rang', () {
      final memoire = Memoire(store, maintenant: () => matin)
        ..ouvrir(article(1))
        ..oublier();
      expect(memoire.ouverts, isEmpty);
      expect(memoire.rang, Rang.lecteur);
      expect(Memoire(store).rang, Rang.lecteur);
    });
  });

  testWidgets('app fermée, le widget annonce la pause qu’on trouvera', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = LocalStore(prefs);
    final widgets = _WidgetsNotes();
    await rafraichirWidgets(
      WpApi(
        client: fakeWordPress([
          [
            for (final id in [1, 2])
              wpPost(
                id: id,
                content: minutesDeTexte(2.4),
                date: matin.toUtc().subtract(Duration(hours: id)),
              ),
          ],
        ]),
      ),
      store,
      Reglages(prefs),
      maintenant: () => matin,
      widgets: widgets,
    );
    expect(widgets.pause?.annonce, 'Deux articles, cinq minutes');
    expect(widgets.moment, Moment.matin);
    expect((store.lire('pause') as Map)['ids'], [1, 2]);
  });
}

class _WidgetsNotes extends PetitsWidgets {
  Pause? pause;
  Moment? moment;

  @override
  Future<void> publier({
    required Pause? pause,
    required Moment moment,
    required echeance,
    required dossier,
  }) async {
    this.pause = pause;
    this.moment = moment;
  }
}
