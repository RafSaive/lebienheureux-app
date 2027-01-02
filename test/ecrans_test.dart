import 'dart:io';

import 'package:flutter/material.dart';
import 'package:lebienheureux/widgets/en_tete.dart';
import 'package:lebienheureux/widgets/manchette.dart';
import 'package:lebienheureux/screens/couverture.dart';
import 'package:lebienheureux/screens/article_reader.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lebienheureux/avis/plan.dart';
import 'package:lebienheureux/ecoute/ecoute_controller.dart';
import 'package:lebienheureux/screens/ecouter_view.dart';
import 'package:lebienheureux/screens/une_view.dart';
import 'package:lebienheureux/state/pause_controller.dart';
import 'package:lebienheureux/state/reglages.dart';
import 'package:lebienheureux/widgets/barre_ecoute.dart';
import 'package:lebienheureux/widgets/barre_onglets.dart';
import 'package:lebienheureux/widgets/nav_strip.dart';
import 'package:provider/provider.dart';

import 'fixtures.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await chargerPolices();
  });
  setUp(mockHomeWidget);

  final noel = DateTime(2026, 12, 24, 12, 32);

  /// Une édition avec de vrais titres, longs, et un dossier.
  final site = fakeWordPress(
    [
      [
        wpPost(
          id: 1,
          title:
              '📱 Une faille d’iOS déjà exploitée touche les iPhone, et la mise '
              'à jour 27.3.1 est à installer ce soir',
          content:
              '<p>Apple corrige une faille. Un VPN n’y change rien.</p>'
              '<h3>Que faire ?</h3><ul><li>Ouvrir les réglages.</li></ul>'
              '<p><em>Sources : <a href="https://exemple.be">Apple</a></em></p>',
          imageUrl: 'https://exemple.be/1',
          date: DateTime.utc(2026, 12, 24, 6),
        ),
        for (var i = 2; i <= 6; i++)
          wpPost(
            id: i,
            title:
                '🇧🇪 Un titre de longueur ordinaire, numéro $i, pour la une',
            content: minutesDeTexte(2),
            imageUrl: 'https://exemple.be/$i',
            date: DateTime.utc(2026, 12, 24, 5 - i ~/ 3),
          ),
      ],
    ],
    byCategory: {
      19: [
        wpPost(id: 60, title: 'Starlink arrive', categoryId: 20),
        wpPost(id: 61, title: 'Les satellites européens', categoryId: 20),
      ],
      20: [
        wpPost(id: 60, title: 'Starlink arrive', categoryId: 20),
        wpPost(id: 61, title: 'Les satellites européens', categoryId: 20),
      ],
    },
  );

  Future<void> toucher(WidgetTester t, String texte) async {
    await t.ensureVisible(find.text(texte).last);
    await t.pumpAndSettle();
    await t.tap(find.text(texte).last);
    await t.pumpAndSettle();
  }

  group('au premier lancement', () {
    testWidgets('cinq étapes, puis le journal, sans rien demander', (t) async {
      final avertisseur = AvertisseurFactice();
      final prefs = await lancer(
        t,
        client: site,
        telephone: faux(maintenant: noel, avertisseur: avertisseur),
        reglages: const {},
      );
      expect(
        find.textContaining('Comment voulez-vous le lire'),
        findsOneWidget,
      );
      await toucher(t, 'Taille classique du journal');
      expect(find.text('1 sur 4'), findsOneWidget);
      await toucher(t, 'Suite');
      await toucher(t, 'iPhone');
      await toucher(t, 'Suite');
      expect(find.text('Les notifications de votre choix'), findsOneWidget);
      for (final s in t.widgetList<Switch>(find.byType(Switch))) {
        expect(s.value, isFalse);
      }
      await toucher(t, 'Suite');
      await toucher(t, 'Ouvrir le journal');

      expect(find.text('Ma pause'), findsWidgets);
      expect(prefs.getBool('accueil_fait'), isTrue);
      expect(prefs.getStringList('appareils'), ['iphone']);
      expect(avertisseur.demandes, 0);
    });

    testWidgets('l’édition de nuit attend qu’on la choisisse', (t) async {
      t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(t.platformDispatcher.clearPlatformBrightnessTestValue);
      bool nuit() =>
          Theme.of(t.element(find.byType(Scaffold).last)).brightness ==
          Brightness.dark;

      // Le soir, sur un téléphone en mode sombre : le papier reste clair.
      final prefs = await lancer(
        t,
        client: site,
        telephone: faux(maintenant: DateTime(2026, 12, 24, 23)),
        reglages: const {},
      );
      expect(nuit(), isFalse);
      await toucher(t, 'Taille classique du journal');
      expect(find.textContaining('Un papier plus sombre'), findsOneWidget);
      await toucher(t, 'Toujours');
      expect(nuit(), isTrue);
      await toucher(t, 'Jamais');
      expect(nuit(), isFalse);
      await toucher(t, 'Comme l’appareil');
      expect(nuit(), isTrue);
      expect(prefs.getString('edition_nuit'), 'telephone');
    });

    testWidgets('l’autorisation vient au premier interrupteur', (t) async {
      final avertisseur = AvertisseurFactice();
      final prefs = await lancer(
        t,
        client: site,
        telephone: faux(maintenant: noel, avertisseur: avertisseur),
        reglages: const {},
      );
      await toucher(t, 'Taille classique du journal');
      await toucher(t, 'Suite');
      await toucher(t, 'Suite');
      await t.tap(find.byType(Switch).first);
      await t.pumpAndSettle();
      expect(avertisseur.demandes, 1);
      expect(Avis.values.where(Reglages(prefs).avis), hasLength(1));
      expect(find.text(avisRefuses), findsNothing);
    });

    testWidgets('chaque nouvel article, si on le demande', (t) async {
      final avertisseur = AvertisseurFactice();
      final prefs = await lancer(
        t,
        client: site,
        telephone: faux(maintenant: noel, avertisseur: avertisseur),
        reglages: const {},
      );
      await toucher(t, 'Taille classique du journal');
      await toucher(t, 'Suite');
      await toucher(t, 'Suite');
      expect(Reglages(prefs).avis(Avis.publications), isFalse);
      await t.ensureVisible(find.byType(Switch).last);
      await t.tap(find.byType(Switch).last);
      await t.pumpAndSettle();
      expect(avertisseur.demandes, 1);
      expect(Reglages(prefs).avis(Avis.publications), isTrue);
      expect(find.textContaining('📰 Nouvel article'), findsOneWidget);
      await t.pump(const Duration(seconds: 2));
      expect(avertisseur.programmes.last, {Avis.publications});
    });

    testWidgets('un refus s’explique et ne laisse rien d’allumé', (t) async {
      final prefs = await lancer(
        t,
        client: site,
        telephone: faux(
          maintenant: noel,
          avertisseur: AvertisseurFactice(accorde: false),
        ),
        reglages: const {},
      );
      await toucher(t, 'Taille classique du journal');
      await toucher(t, 'Suite');
      await toucher(t, 'Suite');
      await t.tap(find.byType(Switch).first);
      await t.pumpAndSettle();
      expect(find.text(avisRefuses), findsOneWidget);
      expect(Avis.values.where(Reglages(prefs).avis), isEmpty);
    });

    testWidgets('une panne se dit aussi, et le second essai marche', (t) async {
      final avertisseur = AvertisseurFactice(enPanne: true);
      final prefs = await lancer(
        t,
        client: site,
        telephone: faux(maintenant: noel, avertisseur: avertisseur),
        reglages: const {},
      );
      await toucher(t, 'Taille classique du journal');
      await toucher(t, 'Suite');
      await toucher(t, 'Suite');
      await t.tap(find.byType(Switch).first);
      await t.pumpAndSettle();
      expect(find.text(avisEnPanne), findsOneWidget);
      expect(Avis.values.where(Reglages(prefs).avis), isEmpty);

      avertisseur.enPanne = false;
      await t.tap(find.byType(Switch).first);
      await t.pumpAndSettle();
      expect(find.text(avisEnPanne), findsNothing);
      expect(Avis.values.where(Reglages(prefs).avis), hasLength(1));
    });

    testWidgets('le grand confort demande d’abord le proche', (t) async {
      final prefs = await lancer(
        t,
        client: site,
        telephone: faux(maintenant: noel),
        reglages: const {},
      );
      await toucher(t, 'Grand confort visuel');
      expect(find.text('1 sur 5'), findsOneWidget);
      expect(prefs.getBool('grand_confort'), isTrue);
      expect(find.byType(TextField), findsNWidgets(2));
    });
  });

  // Un texte qui déborde fait échouer le test tout seul.
  group('au lecteur d’écran', () {
    testWidgets('chaque ligne à toucher est un bouton', (t) async {
      final lecteur = t.ensureSemantics();
      await lancer(
        t,
        client: site,
        telephone: faux(maintenant: noel),
      );
      await toucher(t, 'Dossiers');

      final suivre = find.bySemanticsLabel(RegExp('^Suivre '));
      expect(suivre, findsWidgets);
      expect(
        t.getSemantics(suivre.first),
        isSemantics(isButton: true, hasToggledState: true, hasTapAction: true),
      );
      final dossier = find.bySemanticsLabel(RegExp('épisode'));
      expect(
        t.getSemantics(dossier.first),
        isSemantics(isButton: true, hasToggledState: false, hasTapAction: true),
      );
      lecteur.dispose();
    });
  });

  group('Julie d’abord', () {
    for (final confort in [false, true]) {
      testWidgets('sans elle, la voix du téléphone se propose'
          '${confort ? ', en grand confort' : ''}', (t) async {
        t.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await lancer(
          t,
          client: site,
          taille: const Size(320, 568),
          telephone: faux(maintenant: noel),
          reglages: {
            'accueil_fait': true,
            'grand_confort': confort,
            'ecoute_secours': false,
          },
        );
        if (!confort) await choisirDuree(t, '5 min');
        final bouton = find.textContaining('Écouter cette pause');
        await t.scrollUntilVisible(bouton, 200, scrollable: leDefilement());
        await t.pumpAndSettle();
        await t.tap(bouton);
        await t.pumpAndSettle();
        expect(find.textContaining('Julie n’a pas encore lu'), findsOne);

        await t.tap(find.text('Écouter la voix de l’appareil'));
        await t.pumpAndSettle();
        expect(find.textContaining('Julie n’a pas encore lu'), findsNothing);
        expect(find.byTooltip('Pause'), findsOne);
      });

      testWidgets('au départ, « Écouter » lit toujours'
          '${confort ? ', en grand confort' : ''}', (t) async {
        await lancer(
          t,
          client: site,
          taille: const Size(320, 568),
          telephone: faux(maintenant: noel),
          reglages: {'accueil_fait': true, 'grand_confort': confort},
        );
        if (confort) await toucher(t, 'Lire');
        final titre = find.textContaining('Une faille d’iOS').first;
        await t.ensureVisible(titre);
        await t.pumpAndSettle();
        await t.tap(titre);
        await t.pumpAndSettle();
        final bouton = find.byTooltip('Écouter l’article');
        await t.ensureVisible(bouton);
        await t.pumpAndSettle();
        await t.tap(bouton);
        await t.pumpAndSettle();
        expect(find.byTooltip('Pause'), findsWidgets);
        expect(find.text('Voix de l’appareil, en attendant Julie'), findsOne);
      });

      testWidgets('dans un article, le message reste une barre en bas'
          '${confort ? ', en grand confort' : ''}', (t) async {
        await lancer(
          t,
          client: site,
          taille: const Size(320, 568),
          telephone: faux(maintenant: noel),
          reglages: {
            'accueil_fait': true,
            'grand_confort': confort,
            'ecoute_secours': false,
          },
        );
        if (confort) await toucher(t, 'Lire');
        final titre = find.textContaining('Une faille d’iOS').first;
        await t.ensureVisible(titre);
        await t.pumpAndSettle();
        await t.tap(titre);
        await t.pumpAndSettle();
        final bouton = find.byTooltip('Écouter l’article');
        await t.ensureVisible(bouton);
        await t.pumpAndSettle();
        await t.tap(bouton);
        await t.pumpAndSettle();
        expect(find.textContaining('Julie n’a pas encore lu'), findsOne);
        expect(t.getSize(find.byType(BarreEcoute)).height, lessThan(160));
      });
    }
  });

  testWidgets('un en-tête léger : trois commandes, le reste dans le menu', (
    t,
  ) async {
    await lancer(
      t,
      client: site,
      telephone: faux(maintenant: noel),
    );
    for (final nom in ['Menu', 'Chercher dans le journal']) {
      expect(find.byTooltip(nom).hitTestable(), findsOne);
    }
    expect(find.text('Écouter').hitTestable(), findsOne);
    expect(find.byTooltip('Taille du texte'), findsNothing);
    expect(find.byTooltip('Mes favoris'), findsNothing);

    // Les rubriques tombent sous la date, et la page sous les rubriques.
    await ouvrirToutLeJournal(t);
    final date = t.getTopLeft(
      find
          .descendant(of: find.byType(BandeDuJour), matching: find.byType(Text))
          .first,
    );
    expect(t.getTopLeft(find.text('À LA UNE').first).dx, date.dx);

    await t.tap(find.byTooltip('Menu'));
    await t.pumpAndSettle();
    await t.tap(find.text('TAILLE DU TEXTE'));
    await t.pumpAndSettle();
    expect(find.text('Aa'), findsAtLeast(4));
    await t.tapAt(const Offset(200, 100));
    await t.pumpAndSettle();

    await t.tap(find.byTooltip('Menu'));
    await t.pumpAndSettle();
    await t.tap(find.text('MES FAVORIS'));
    await t.pumpAndSettle();
    expect(find.text('Mes favoris'), findsOne);
  });

  testWidgets('les commandes prennent peu de hauteur sur iPhone', (t) async {
    await lancer(
      t,
      client: site,
      telephone: faux(maintenant: noel),
    );
    t.view.padding = FakeViewPadding(
      top: 59 * t.view.devicePixelRatio,
      bottom: 34 * t.view.devicePixelRatio,
    );
    addTearDown(t.view.resetPadding);
    await t.pumpAndSettle();
    expect(t.getSize(find.byType(BarreOnglets)).height, lessThan(72));
    expect(t.getSize(find.byTooltip('Menu')).height, 44);
    for (final nom in ['Dossiers', 'À faire', 'Secours']) {
      final touche = find.ancestor(
        of: find.text(nom),
        matching: find.byType(InkWell),
      );
      expect(t.getSize(touche.first).height, greaterThanOrEqualTo(44));
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('les outils du Labo ouvrent la page Secours, en icônes', (
    t,
  ) async {
    await lancer(
      t,
      client: site,
      telephone: faux(maintenant: noel),
    );
    await toucher(t, 'Secours');
    final titre = t.getTopLeft(find.textContaining('Que s’est-il passé')).dy;
    const outils = [
      'Arnaque ou\u00a0pas\u00a0?',
      'Nettoyer un\u00a0lien',
      'Lire un QR\u00a0code',
      'Photo sans\u00a0lieu',
    ];
    // Une seule rangée, au-dessus du reste.
    expect({for (final o in outils) t.getTopLeft(find.text(o)).dy}.length, 1);
    expect(t.getBottomLeft(find.text(outils.first)).dy, lessThan(titre));
    await toucher(t, outils[1]);
    expect(find.textContaining('Collez un lien'), findsOneWidget);
  });

  group('les quatre onglets du bas', () {
    const noms = ['Journal', 'Dossiers', 'À faire', 'Secours'];
    Finder onglet(String nom) => find.descendant(
      of: find.byType(BarreOnglets),
      matching: find.text(nom),
    );
    final site = fakeWordPress([
      [for (var i = 1; i <= 3; i++) wpPost(id: i, title: 'Article $i')],
    ]);

    /// Le geste de retour mène à la couverture, au lieu de quitter l'app.
    bool retourPossible(WidgetTester t) => !t
        .widget<PopScope>(
          find
              .ancestor(
                of: find.byType(BarreOnglets),
                matching: find.byWidgetPredicate((w) => w is PopScope),
              )
              .first,
        )
        .canPop;

    testWidgets('Le Journal garde la une et les rubriques', (t) async {
      await lancer(t, client: site);
      final places = [for (final n in noms) t.getCenter(onglet(n)).dx];
      expect(places, [...places]..sort());
      expect(find.byType(NavStrip), findsNothing);
      expect(retourPossible(t), isFalse);

      await ouvrirToutLeJournal(t);
      NavStrip bandeau() => t.widget(find.byType(NavStrip));
      expect(bandeau().selected, 'une');
      expect(find.byType(UneView), findsOne);

      // Une rubrique attend qu'on y revienne ; retoucher l'onglet ramène là
      // où s'ouvre l'app.
      await toucher(t, 'ACTUALITÉS');
      expect(bandeau().selected, 'actualites');
      await t.tap(onglet('Dossiers'));
      await t.pumpAndSettle();
      await t.tap(onglet('Journal'));
      await t.pumpAndSettle();
      expect(bandeau().selected, 'actualites');
      await t.tap(onglet('Journal'));
      await t.pumpAndSettle();
      expect(find.byType(Couverture), findsOne);
      expect(find.byType(NavStrip), findsNothing);
      // La retoucher encore ne change pas de page.
      await t.tap(onglet('Journal'));
      await t.pumpAndSettle();
      expect(find.byType(Couverture), findsOne);

      await ouvrirToutLeJournal(t);
      expect(retourPossible(t), isTrue);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('Ma pause'), findsOne);
      expect(find.byType(NavStrip), findsNothing);
    });

    testWidgets(
      'De partout dans le journal, un toucher ramène à l’ouverture',
      (t) async {
        await lancer(t, client: site);
        final une = find.byType(Couverture);
        Future<void> revenir(Finder par) async {
          expect(une, findsNothing);
          await t.tap(par);
          await t.pumpAndSettle();
          expect(une, findsOne);
        }

        final manchette = find.byType(EnTete);
        await ouvrirToutLeJournal(t);
        await revenir(find.text('À LA UNE'));
        await ouvrirToutLeJournal(t);
        await toucher(t, 'ACTUALITÉS');
        await revenir(manchette);
        for (final nom in ['Dossiers', 'À faire', 'Secours']) {
          await t.tap(onglet(nom));
          await t.pumpAndSettle();
          await revenir(manchette);
        }
        await choisirDuree(t, '2 min');
        await revenir(manchette);

        // Le pli ouvert reste dans le journal : sa manchette, ses onglets.
        await toucher(t, 'Déplier');
        expect(find.byType(LesTitres), findsOne);
        expect(find.byType(BarreOnglets), findsOne);
        await revenir(manchette);

        // Le titre courant d'un article, même ouvert depuis le pli.
        await toucher(t, 'Déplier');
        await t.tap(find.byType(LigneTitre).last);
        await t.pumpAndSettle();
        expect(find.byType(ArticleReader), findsOne);
        await t.tap(find.byType(TitreCourant));
        await t.pumpAndSettle();
        expect(find.byType(ArticleReader), findsNothing);
        expect(une, findsOne);

        // Sur iPhone, le bord gauche aussi.
        await toucher(t, 'Déplier');
        await t.dragFrom(const Offset(5, 400), const Offset(150, 0));
        await t.pumpAndSettle();
        expect(
          une,
          debugDefaultTargetPlatformOverride == TargetPlatform.iOS
              ? findsOne
              : findsNothing,
        );
      },
      variant: TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );

    for (final (largeur, echelle) in [
      (320.0, 1.0),
      (320.0, 2.0),
      (402.0, 2.0),
    ]) {
      testWidgets('$largeur points, texte × $echelle : noms entiers', (
        t,
      ) async {
        t.platformDispatcher.textScaleFactorTestValue = echelle;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await lancer(t, client: site, taille: Size(largeur, 800));
        for (final nom in noms) {
          final texte = t.renderObject<RenderParagraph>(
            find.descendant(of: onglet(nom), matching: find.byType(RichText)),
          );
          expect(texte.didExceedMaxLines, isFalse, reason: nom);
          // Jamais plus petits que d'habitude, et plus grands sur demande.
          expect(
            texte.textScaler.scale(12.5),
            greaterThan(echelle > 1 ? 13.5 : 12.2),
            reason: nom,
          );
        }
      });
    }
  });

  group('écouter, en grand confort', () {
    const confort = {'accueil_fait': true, 'grand_confort': true};

    testWidgets('sans réseau, on ne dit pas que tout est écouté', (t) async {
      var reseau = false;
      await lancer(
        t,
        client: MockClient((r) async {
          if (!reseau) throw const SocketException('tunnel');
          return http.Response.fromStream(
            await site.send(http.Request(r.method, r.url)),
          );
        }),
        reglages: confort,
      );
      expect(find.text('Vous avez tout écouté.'), findsNothing);
      reseau = true;
      await toucher(t, 'RÉESSAYER');
      expect(find.text('Écouter le journal'), findsOne);
      expect(find.text('AU PROGRAMME'), findsOne);
    });

    testWidgets('un article écouté jusqu’au bout ne revient pas', (t) async {
      final lecteur = LecteurFactice();
      await lancer(
        t,
        client: site,
        telephone: faux(lecteur: lecteur, maintenant: noel),
        reglages: const {...confort, 'compter': false},
      );
      PauseController pause() =>
          t.element(find.byType(EcouterView)).read<PauseController>();
      final prevus = pause().pause!.articles;
      expect(prevus.length, greaterThan(1));
      final ecoute = t
          .element(find.byType(EcouterView))
          .read<EcouteController>();

      // Le premier jusqu'au bout, puis on saute le deuxième.
      await ecoute.ecouter(prevus);
      while (ecoute.rang == 0) {
        lecteur.finir();
        await t.pump();
      }
      await ecoute.suivant();
      await ecoute.arreter();
      await t.pumpAndSettle();
      expect(pause().ouvert(prevus[0]), isTrue);
      expect(pause().ouvert(prevus[1]), isFalse);
      expect(pause().finie, isFalse);

      for (final a in prevus) {
        await ecoute.ecouter([a]);
        while (ecoute.active) {
          lecteur.finir();
          await t.pump();
        }
      }
      await t.pumpAndSettle();
      expect(pause().finie, isTrue);
      expect(find.text('Vous avez tout écouté.'), findsOne);
      await toucher(t, 'Encore une pause');
      expect(
        pause().pause!.articles.map((a) => a.id),
        isNot(contains(prevus.first.id)),
      );
    });
  });

  group('rien ne déborde', () {
    for (final (nom, taille, echelle) in const [
      ('petit téléphone', Size(320, 568), 1.0),
      ('petit téléphone, grands caractères', Size(320, 568), 1.6),
      ('iPhone, très grands caractères', Size(402, 874), 2.0),
      ('tablette couchée', Size(1180, 820), 1.0),
    ]) {
      for (final confort in [false, true]) {
        testWidgets('accueil, $nom${confort ? ', grand confort' : ''}', (
          t,
        ) async {
          t.platformDispatcher.textScaleFactorTestValue = echelle;
          addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          await lancer(
            t,
            client: site,
            taille: taille,
            telephone: faux(maintenant: noel),
            reglages: const {},
          );
          await toucher(
            t,
            confort ? 'Grand confort visuel' : 'Taille classique du journal',
          );
          while (find.text('Suite').evaluate().isNotEmpty) {
            await toucher(t, 'Suite');
          }
          await toucher(t, 'Ouvrir le journal');
        });
        for (final soir in [false, true]) {
          testWidgets(
            '$nom${confort ? ', grand confort' : ''}${soir ? ', le soir' : ''}',
            (t) async {
              t.platformDispatcher.textScaleFactorTestValue = echelle;
              addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
              await lancer(
                t,
                client: site,
                taille: taille,
                telephone: faux(
                  maintenant: soir ? DateTime(2026, 12, 24, 21, 10) : noel,
                  lexique: lexiqueDuJournal(),
                ),
                reglages: {
                  'accueil_fait': true,
                  'grand_confort': confort,
                  if (soir) 'edition_nuit': 'auto',
                  'appareils': ['iphone', 'windows'],
                  'dossiers_suivis': ['20'],
                  'proche_nom': 'Bénédicte',
                  'proche_numero': '0470 12 34 56',
                },
              );
              // Toute la une, et la journée d'avant.
              await toucher(t, confort ? 'Lire' : 'Journal');
              if (confort) {
                await choisirDuree(t, '5 min');
                await t.scrollUntilVisible(
                  find.text('Ouvrir le journal ›'),
                  300,
                  scrollable: leDefilement(),
                );
                await toucher(t, 'Ouvrir le journal ›');
              }
              for (var i = 0; i < 8; i++) {
                await t.drag(
                  leDefilement(),
                  const Offset(0, -450),
                  warnIfMissed: false,
                );
                await t.pumpAndSettle();
              }
              if (confort) {
                await t.tap(find.byTooltip('Retour').last);
                await t.pumpAndSettle();
              }
              final onglets = confort
                  ? ['Lire', 'Secours', 'Écouter']
                  : ['Dossiers', 'À faire', 'Secours', 'Journal'];
              for (final o in onglets) {
                await t.tap(find.text(o).last);
                await t.pumpAndSettle();
                for (var i = 0; i < 4; i++) {
                  // Le milieu de la couverture est réservé à la poignée.
                  await t.dragFrom(
                    t.getCenter(leDefilement()) + const Offset(55, 0),
                    const Offset(0, -450),
                  );
                  await t.pumpAndSettle();
                }
              }
              await t.tap(find.byTooltip('Menu'));
              await t.pumpAndSettle();
              await toucher(t, 'RÉGLAGES');
              await t.scrollUntilVisible(
                find.text('Ce que le journal compte'),
                200,
                scrollable: leDefilement(),
              );
              await toucher(t, 'Ce que le journal compte');
              await t.tap(find.byTooltip('Retour').last);
              await t.pumpAndSettle();
              for (var i = 0; i < 6; i++) {
                await t.drag(
                  leDefilement(),
                  const Offset(0, -450),
                  warnIfMissed: false,
                );
                await t.pumpAndSettle();
              }
            },
          );
        }
      }
    }
  });
}
