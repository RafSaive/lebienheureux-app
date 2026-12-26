import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lebienheureux/ecoute/ecoute_controller.dart';
import 'package:lebienheureux/ecoute/ecran_verrouille.dart';
import 'package:lebienheureux/ecoute/edition_lue.dart';
import 'package:lebienheureux/ecoute/voiture.dart';
import 'package:lebienheureux/services/petits_widgets.dart';
import 'package:lebienheureux/state/edition_controller.dart';
import 'package:provider/provider.dart';

import 'fixtures.dart';

const _liaisons = 'https://lebienheureux.be/audio/liaisons-2026-10-20.m4a';

Map<String, dynamic> _edition({
  String jour = '2026-10-20',
  List<int> sujets = const [3, 1, 2],
}) => {
  'id': 900,
  'post': null,
  'source_url': _liaisons,
  'description': {
    'rendered':
        '<p>Édition lue\u00a0: $jour. accueil 0.50-30.25, '
        '${[for (final (i, s) in sujets.indexed) '$s ${31 + i * 10}.00-${39 + i * 10}.50'].join(', ')}, '
        'fin 80.00-95.00. Voix de synthèse\u00a0: Estelle '
        '(Kyutai, CC BY 4.0).</p>',
  },
};

Map<String, dynamic> _lecture(int id) => {
  'id': 800 + id,
  'post': id,
  'source_url': 'https://lebienheureux.be/audio/article-$id.m4a',
  'description': {
    'rendered':
        '<p>Texte lu\u00a0: version du 2026-10-20T06:00:00, 0 EDIT.</p>',
  },
  'media_details': {'length': 180},
};

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  group('Le fichier du jour', () {
    test('dit l’ordre des sujets et où commence chaque transition', () {
      final e = EditionLue.fromWp(_edition())!;
      expect(e.cle, '2026-10-20');
      expect(e.accueil, '$_liaisons#t=0.50,30.25');
      expect([for (final s in e.sujets) s.article], [3, 1, 2]);
      expect(e.transition(1), '$_liaisons#t=41.00,49.50');
      expect(e.fin, '$_liaisons#t=80.00,95.00');
      final extrait = EditionLue.lireExtrait(e.transition(1)!)!;
      expect(extrait.url, _liaisons);
      expect(extrait.debut, const Duration(seconds: 41));
      expect(extrait.fin, const Duration(milliseconds: 49500));
      expect(EditionLue.lireExtrait(_liaisons), isNull);
    });

    test('un autre son du site n’est pas une édition', () {
      expect(EditionLue.fromWp(_lecture(1)), isNull);
      expect(EditionLue.fromWp(_edition(sujets: [])), isNull);
      expect(
        EditionLue.fromWp({
          ..._edition(),
          'description': {'rendered': '<p>Essai interne. Édition lue.</p>'},
        }),
        isNull,
      );
    });
  });

  group('Dans l’app', () {
    late LecteurFactice lecteur;
    late EcranVerrouille voiture;

    final articles = [
      for (final id in [1, 2, 3, 4])
        wpPost(
          id: id,
          title: 'Sujet $id',
          date: DateTime.utc(2026, 10, 20, id),
        ),
    ];

    Future<EditionController> ouvrir(
      WidgetTester tester, {
      Map<String, dynamic>? edition,
      List<int> lus = const [1, 2, 3, 4],
      Map<String, Object> reglages = const {'accueil_fait': true},
    }) async {
      mockHomeWidget();
      lecteur = LecteurFactice();
      voiture = EcranVerrouille();
      await lancer(
        tester,
        client: fakeWordPress(
          [articles.reversed.toList()],
          media: [edition ?? _edition(), for (final id in lus) _lecture(id)],
        ),
        telephone: faux(
          maintenant: DateTime(2026, 10, 20, 7, 30),
          lecteur: lecteur,
          ecranVerrouille: voiture,
        ),
        reglages: reglages,
      );
      return tester
          .element(find.byType(Scaffold).first)
          .read<EditionController>();
    }

    String son(int id) => 'https://lebienheureux.be/audio/article-$id.m4a';

    testWidgets('un geste, et tout s’enchaîne dans l’ordre de la rédaction', (
      tester,
    ) async {
      final c = await ouvrir(tester);
      expect(find.text('Écouter l’édition du jour'), findsOneWidget);
      expect(
        find.text('3 sujets, 9 min, présentés par Estelle'),
        findsOneWidget,
      );
      await tester.tap(find.text('Écouter l’édition du jour'));
      await tester.pumpAndSettle();
      for (var i = 0; i < 7; i++) {
        lecteur.finir();
        await tester.pumpAndSettle();
      }
      final e = c.edition!;
      expect(lecteur.joues, [
        e.accueil,
        for (final id in [3, 1, 2]) ...[e.transition(id), son(id)],
        e.fin,
      ]);
      expect(find.text('Sujet 3 sur 3'), findsOneWidget);
      lecteur.finir();
      await tester.pumpAndSettle();
      expect(c.entendue, isTrue);
      expect(find.text('Vous avez tout entendu'), findsOneWidget);
    });

    testWidgets('moteur coupé, elle reprend au sujet laissé en route', (
      tester,
    ) async {
      final c = await ouvrir(tester);
      await c.ecouter();
      for (var i = 0; i < 3; i++) {
        lecteur.finir();
        await tester.pumpAndSettle();
      }
      final ecoute = tester
          .element(find.byType(Scaffold).first)
          .read<EcouteController>();
      expect(ecoute.article!.id, 1);
      await ecoute.arreter();
      await tester.pumpAndSettle();
      expect(find.text('Vous en étiez au sujet 2 sur 3'), findsOneWidget);
      await tester.tap(find.text('Reprendre l’édition'));
      await tester.pumpAndSettle();
      // Pas de second « Bonjour », mais la transition du sujet.
      expect(lecteur.joues.first, c.edition!.transition(1));
      expect(c.enCours, isTrue);
    });

    testWidgets('un sujet pas encore lu saute, avec sa transition', (
      tester,
    ) async {
      final c = await ouvrir(tester, lus: [2, 3]);
      expect([for (final a in c.articles) a.id], [3, 2]);
    });

    testWidgets('une édition d’avant-hier n’est plus proposée', (tester) async {
      final c = await ouvrir(tester, edition: _edition(jour: '2026-10-18'));
      expect(c.edition, isNull);
      expect(find.textContaining('Écouter l’édition'), findsNothing);
    });

    testWidgets('celle de la veille attend que la nouvelle soit prête', (
      tester,
    ) async {
      await ouvrir(tester, edition: _edition(jour: '2026-10-19'));
      expect(find.text('Écouter l’édition d’hier'), findsOneWidget);
    });

    testWidgets('en grand confort aussi', (tester) async {
      await ouvrir(
        tester,
        reglages: const {'accueil_fait': true, 'grand_confort': true},
      );
      expect(find.text('Écouter l’édition du jour'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('la voiture a l’édition en première ligne', (tester) async {
      await ouvrir(tester);
      final lignes = await voiture.getChildren(AudioService.browsableRootId);
      expect(
        [for (final l in lignes) (l.title, l.playable)],
        [('L’édition du 20 octobre', true), ('Les derniers articles', false)],
      );
      await voiture.playFromMediaId(lignes.first.id);
      await tester.pumpAndSettle();
      expect(lecteur.joue, isTrue);
      expect(voiture.mediaItem.value!.title, 'Sujet 3');
      expect(
        voiture.mediaItem.value!.album,
        'Sujet 1 sur 3, édition du 20 octobre',
      );
      expect(
        voiture.playbackState.value.systemActions,
        containsAll([MediaAction.playFromMediaId, MediaAction.playFromSearch]),
      );
    });

    testWidgets(
      'la voiture peut choisir un article, ou demander à voix haute',
      (tester) async {
        final c = await ouvrir(tester);
        final choix = await voiture.getChildren('articles');
        expect(choix.first.title, 'Sujet 4');
        await voiture.playFromMediaId(choix[1].id);
        await tester.pumpAndSettle();
        expect(voiture.mediaItem.value!.title, 'Sujet 3');
        expect(c.enCours, isFalse);
        await voiture.playFromSearch('lance le journal');
        await tester.pumpAndSettle();
        expect(c.enCours, isTrue);
      },
    );

    testWidgets('l’iPhone demande la même chose, sans ouvrir l’app', (
      tester,
    ) async {
      final c = await ouvrir(tester);
      Future<Object?> demander(String methode, [String? id]) async {
        Object? reponse;
        final demande = tester.binding.defaultBinaryMessenger
            .handlePlatformMessage(
              Voiture.canal.name,
              const StandardMethodCodec().encodeMethodCall(
                MethodCall(methode, id),
              ),
              (r) => reponse = const StandardMethodCodec().decodeEnvelope(r!),
            );
        await tester.pumpAndSettle();
        await demande;
        return reponse;
      }

      final lignes = (await demander('lignes'))! as List;
      expect(lignes.first, {
        'id': 'edition',
        'titre': 'L’édition du 20 octobre',
        'texte': '9 minutes, lues par Estelle',
      });
      expect(lignes, hasLength(5));

      expect(await demander('lire', 'article/2'), isTrue);
      expect(voiture.mediaItem.value!.title, 'Sujet 2');
      expect(await demander('ecouter'), isTrue);
      // Ce qui joue déjà continue ; rien ne repart de zéro.
      expect(voiture.mediaItem.value!.title, 'Sujet 2');
      await voiture.controleur!.arreter();
      expect(await demander('ecouter'), isTrue);
      expect(c.enCours, isTrue);
    });

    testWidgets('le widget annonce l’édition du jour', (tester) async {
      final c = await ouvrir(tester);
      expect(PetitsWidgets.contenuEdition(c), {
        'titre': 'L’édition du 20 octobre',
        'detail': '3 sujets, 9 min',
        'jusqua': DateTime(2026, 10, 21, 12).millisecondsSinceEpoch / 1000,
      });
    });

    testWidgets('sans édition fraîche, le widget ne promet rien', (
      tester,
    ) async {
      final c = await ouvrir(tester, edition: _edition(jour: '2026-10-18'));
      expect(PetitsWidgets.contenuEdition(c), {'titre': ''});
    });
  });
}
