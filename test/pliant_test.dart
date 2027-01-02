import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lebienheureux/models/secours.dart';
import 'package:lebienheureux/screens/accueil_screen.dart';
import 'package:lebienheureux/screens/changements_screen.dart';
import 'package:lebienheureux/screens/favorites_screen.dart';
import 'package:lebienheureux/screens/labo_screen.dart';
import 'package:lebienheureux/screens/numeros_screen.dart';
import 'package:lebienheureux/screens/reglages_screen.dart';
import 'package:lebienheureux/screens/search_screen.dart';
import 'package:lebienheureux/screens/secours_view.dart';
import 'package:lebienheureux/theme.dart';
import 'package:lebienheureux/widgets/article_html.dart';
import 'package:lebienheureux/widgets/barre_onglets.dart';
import 'package:lebienheureux/widgets/image_fondue.dart';
import 'package:lebienheureux/widgets/journal_bits.dart';
import 'package:lebienheureux/widgets/journal_plie.dart';
import 'package:lebienheureux/widgets/mise_en_page.dart';
import 'package:lebienheureux/widgets/nav_strip.dart';
import 'package:lebienheureux/widgets/skeleton.dart';

import 'fixtures.dart';

/// Une forme d'écran : sa taille, ses bords, son pli, en points.
class Forme {
  const Forme(this.nom, this.taille, {this.bords = EdgeInsets.zero, this.pli});

  final String nom;
  final Size taille;
  final EdgeInsets bords;

  /// Le pli vertical, quand le système l'annonce (Android).
  final double? pli;

  static const duoFerme = Forme(
    'iPhone Duo fermé',
    Size(466, 678),
    bords: EdgeInsets.only(right: 84, bottom: 34),
  );
  static const duoOuvert = Forme(
    'iPhone Duo ouvert',
    Size(951, 669),
    bords: EdgeInsets.only(right: 84, bottom: 34),
  );
  static const duoDebout = Forme(
    'iPhone Duo ouvert, debout',
    Size(669, 951),
    bords: EdgeInsets.only(top: 82, bottom: 34),
  );
  static const foldFerme = Forme(
    'Galaxy Z Fold fermé',
    Size(448, 717),
    bords: EdgeInsets.only(top: 30, bottom: 24),
  );
  static const foldOuvert = Forme(
    'Galaxy Z Fold ouvert',
    Size(960, 720),
    bords: EdgeInsets.only(top: 30, bottom: 24),
    pli: 480,
  );
  static const foldCarre = Forme(
    'Galaxy Z Fold plus ancien, presque carré',
    Size(750, 832),
    bords: EdgeInsets.only(top: 30, bottom: 24),
    pli: 375,
  );

  static const toutes = [
    duoFerme,
    duoOuvert,
    duoDebout,
    foldFerme,
    foldOuvert,
    foldCarre,
  ];
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr_FR');
    await chargerPolices();
  });
  setUp(mockHomeWidget);

  final noel = DateTime(2026, 12, 24, 20, 12);

  /// Soixante articles, quatre par jour ; le premier est long, sous les 10 000
  /// signes au-delà desquels il se prépare dans un autre fil.
  List<Map<String, dynamic>> articles() => [
    for (var i = 0; i < 60; i++)
      wpPost(
        id: 1000 - i,
        title: 'Article $i, avec un titre assez long pour tenir deux lignes',
        imageUrl: 'https://exemple.be/$i',
        content: i == 0
            ? [
                for (var n = 0; n < 36; n++)
                  '<p>Paragraphe $n. ${'mot ' * (20 + n % 7 * 12)}</p>',
              ].join()
            : minutesDeTexte(1),
        date: DateTime.utc(
          2026,
          12,
          24,
          17,
        ).subtract(Duration(days: i ~/ 4, hours: i % 4)),
      ),
  ];

  void prendre(WidgetTester t, Forme f) {
    const dpr = 3.0;
    t.view
      ..devicePixelRatio = dpr
      ..physicalSize = f.taille * dpr
      ..padding = FakeViewPadding(
        top: f.bords.top * dpr,
        right: f.bords.right * dpr,
        bottom: f.bords.bottom * dpr,
      )
      ..displayFeatures = [
        if (f.pli case final x?)
          ui.DisplayFeature(
            bounds: Rect.fromLTRB(x, 0, x, f.taille.height),
            type: ui.DisplayFeatureType.fold,
            state: ui.DisplayFeatureState.postureFlat,
          ),
      ];
  }

  Future<void> ouvrir(WidgetTester t, Forme f) async {
    await lancer(
      t,
      client: fakeWordPress(
        [articles()],
        byCategory: {
          for (final id in [1, 4, 5, 9])
            id: [
              for (var i = 0; i < 5; i++)
                wpPost(
                  id: id * 10000 + i,
                  title: 'Rubrique $id, article $i',
                  imageUrl: 'https://exemple.be/r$id$i',
                ),
            ],
        },
      ),
      telephone: faux(maintenant: noel, lexique: lexiqueDuJournal()),
      reglages: const {
        'accueil_fait': true,
        'appareils': ['iphone', 'windows'],
        'dossiers_suivis': ['20'],
      },
      taille: f.taille,
    );
    prendre(t, f);
    await t.pumpAndSettle();
  }

  Future<void> toucher(WidgetTester t, String texte) async {
    await t.tap(find.text(texte).hitTestable().first);
    await t.pumpAndSettle();
  }

  /// Le premier article, trop long pour la pause : on l'ouvre depuis la une.
  Future<void> lireLeLong(WidgetTester t) async {
    await ouvrirToutLeJournal(t);
    await t.tap(find.textContaining('Article 0,').hitTestable().first);
    await t.pumpAndSettle();
  }

  /// Ce qui est écrit à l'abscisse [x], sous [haut].
  ///
  /// La barre du bas ne compte pas : de ses cinq onglets, celui du milieu est
  /// forcément au milieu. Le bandeau des rubriques non plus : il défile de côté
  /// d'un bord à l'autre.
  List<String> ecritSur(WidgetTester t, double x, {double haut = 0}) => [
    for (final e in find.byType(RichText).hitTestable().evaluate())
      if (e.findAncestorWidgetOfExactType<BarreOnglets>() == null &&
          e.findAncestorWidgetOfExactType<NavStrip>() == null)
        if (e.renderObject case final RenderParagraph p)
          for (final b in p.getBoxesForSelection(
            TextSelection(
              baseOffset: 0,
              extentOffset: p.text.toPlainText().length,
            ),
          ))
            if (p.localToGlobal(b.toRect().topLeft) case final o)
              if (o.dy > haut && o.dx < x && o.dx + b.right - b.left > x)
                p.text.toPlainText(),
  ];

  for (final f in Forme.toutes) {
    testWidgets('${f.nom} : rien ne déborde', (t) async {
      await ouvrir(t, f);
      for (final onglet in ['Dossiers', 'À faire', 'Secours', 'Journal']) {
        await toucher(t, onglet);
        await t.drag(laPage(), const Offset(0, -500));
        await t.pumpAndSettle();
      }
      for (final page in ['Journal', 'ACTUALITÉS']) {
        page == 'Journal'
            ? await ouvrirToutLeJournal(t)
            : await toucher(t, page);
        for (var i = 0; i < 4; i++) {
          await t.drag(laPage(), const Offset(0, -600));
          await t.pumpAndSettle();
        }
      }
    });
  }

  group('le journal ouvert', () {
    for (final f in [Forme.duoOuvert, Forme.foldOuvert, Forme.foldCarre]) {
      testWidgets('${f.nom} : rien d’écrit sous le pli', (t) async {
        final pli = f.taille.width / 2;
        await ouvrir(t, f);
        await choisirDuree(t, '5 min');
        // Sous la barre du haut.
        final page = f.bords.top + 44;
        final haut = f.bords.top + 44;
        final une = find.textContaining('Article 1,');
        final suivant = find.textContaining('Article 2,');
        expect(t.getTopRight(une).dx, lessThan(pli - 15));
        expect(t.getTopLeft(suivant).dx, greaterThan(pli + 15));
        expect(ecritSur(t, pli, haut: page), isEmpty);

        await t.tap(find.byType(BackButton));
        await t.pumpAndSettle();
        await lireLeLong(t);
        final texte = find.textContaining('Paragraphe 0.', findRichText: true);
        expect(t.getTopLeft(texte.first).dx, greaterThan(pli + 15));
        expect(ecritSur(t, pli, haut: haut), isEmpty);
        await t.tap(find.byType(BackButton));
        await t.pumpAndSettle();

        for (var i = 0; i < 6; i++) {
          expect(ecritSur(t, pli, haut: haut), isEmpty);
          await t.drag(laPage(), const Offset(0, -500));
          await t.pumpAndSettle();
        }
      });
    }

    for (final f in [Forme.duoOuvert, Forme.foldOuvert, Forme.foldCarre]) {
      testWidgets('${f.nom} : les autres écrans évitent le pli aussi', (
        t,
      ) async {
        await ouvrir(t, f);
        final navigateur = t.state<NavigatorState>(
          find.byType(Navigator).first,
        );
        final ecrans = <String, Widget>{
          'réglages': const ReglagesScreen(),
          'mises à jour': const ChangementsScreen(),
          'liens': const LienScreen(texte: 'https://exemple.be/?utm_source=a'),
          'photo': const PhotoScreen(),
          'collection': const CollectionScreen(),
          'recherche': const SearchScreen(),
          'favoris': const FavoritesScreen(),
          'fin du rouleau': const SearchScreen(depart: 'article'),
          'bienvenue': AccueilScreen(onFini: navigateur.pop),
          for (final fiche in fichesSecours)
            fiche.question: FicheScreen(fiche: fiche),
        };
        for (final MapEntry(key: nom, value: ecran) in ecrans.entries) {
          unawaited(
            navigateur.push(MaterialPageRoute<void>(builder: (_) => ecran)),
          );
          await t.pumpAndSettle();
          if (nom == 'fin du rouleau') {
            final fin = find.textContaining('vous avez tout lu');
            for (var i = 0; i < 40 && fin.evaluate().isEmpty; i++) {
              await t.drag(laPage(), const Offset(0, -600));
              await t.pumpAndSettle();
            }
            await t.drag(laPage(), const Offset(0, -600));
            await t.pumpAndSettle();
            expect(fin.hitTestable(), findsOne);
          }
          expect(ecritSur(t, f.taille.width / 2), isEmpty, reason: nom);
          if (ecran is AccueilScreen) {
            await toucher(t, 'Taille classique du journal');
            for (var i = 1; i < 5; i++) {
              expect(ecritSur(t, f.taille.width / 2), isEmpty, reason: '$i');
              if (i < 4) await toucher(t, 'Suite');
            }
          }
          navigateur.popUntil((r) => r.isFirst);
          await t.pumpAndSettle();
        }
        // Les pages ouvertes depuis les réglages.
        for (final ligne in [
          'Notifications',
          'La notification polie',
          'Mes appareils',
          'Ce que le journal compte',
        ]) {
          unawaited(
            navigateur.push(
              MaterialPageRoute<void>(builder: (_) => const ReglagesScreen()),
            ),
          );
          await t.pumpAndSettle();
          await toucher(t, ligne);
          expect(ecritSur(t, f.taille.width / 2), isEmpty, reason: ligne);
          navigateur.popUntil((r) => r.isFirst);
          await t.pumpAndSettle();
        }
      });
    }

    testWidgets('l’attente se range aussi sur deux pages', (t) async {
      prendre(t, Forme.duoOuvert);
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: buildTheme(Encres.jour()),
          home: const Scaffold(body: Cadre(child: UneSkeleton())),
        ),
      );
      final gris = find.descendant(
        of: find.byType(UneSkeleton),
        matching: find.byType(ColoredBox),
      );
      expect(gris, findsAtLeast(8));
      for (final e in gris.evaluate()) {
        final b = e.renderObject! as RenderBox;
        final x = b.localToGlobal(Offset.zero).dx;
        expect(x < 475 && x + b.size.width > 475, isFalse);
      }
    });

    testWidgets('de très grands caractères reprennent toute la largeur', (
      t,
    ) async {
      t.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await ouvrir(t, Forme.duoOuvert);
      await choisirDuree(t, '5 min');
      final gauche = t.getTopLeft(find.textContaining('Article 1,')).dx;
      await t.drag(laPage(), const Offset(0, -900));
      await t.pumpAndSettle();
      final suivant = find.textContaining('Article 2,');
      expect(t.getTopLeft(suivant).dx, gauche);
    });
  });

  group('les commandes', () {
    testWidgets('sur l’iPhone Duo, elles vont sous l’heure', (t) async {
      for (final f in [Forme.duoFerme, Forme.duoOuvert]) {
        await ouvrir(t, f);
        final bord = f.taille.width - f.bords.right;
        for (final nom in ['Journal', 'Dossiers', 'À faire', 'Secours']) {
          final onglet = find.descendant(
            of: find.byType(BarreOnglets),
            matching: find.text(nom),
          );
          expect(t.getTopLeft(onglet).dx, greaterThanOrEqualTo(bord));
        }
        await lireLeLong(t);
        expect(find.byType(AppBar), findsNothing);
        expect(
          t.getTopLeft(find.byTooltip('Cet article')).dx,
          greaterThanOrEqualTo(bord),
        );
        await t.tap(find.byType(BackButton));
        await t.pumpAndSettle();
        expect(find.byType(BarreOnglets), findsOne);
      }
    });

    testWidgets('un téléphone, même couché, les garde en bas', (t) async {
      await ouvrir(t, const Forme('iPhone', Size(402, 874)));
      expect(t.getSize(find.byType(BarreOnglets)).width, 402);
      await ouvrir(t, const Forme('iPhone couché', Size(874, 402)));
      expect(t.getSize(find.byType(BarreOnglets)).width, 874);
    });
  });

  group('plier et déplier garde la place', () {
    /// Le premier texte visible sous le haut de la page.
    String enHaut(WidgetTester t, Finder ou, RegExp quoi, double haut) {
      final visibles = <(double, String)>[
        for (final e
            in find
                .descendant(of: ou, matching: find.byType(RichText))
                .evaluate())
          if (e.renderObject case final RenderParagraph p)
            if (quoi.firstMatch(p.text.toPlainText())?.group(0)
                case final texte?)
              if (p.localToGlobal(Offset(0, p.size.height)).dy > haut + 1)
                (p.localToGlobal(Offset.zero).dy, texte),
      ]..sort((a, b) => a.$1.compareTo(b.$1));
      return visibles.first.$2;
    }

    for (final (ferme, ouvert) in const [
      (Forme.duoFerme, Forme.duoOuvert),
      (Forme.foldFerme, Forme.foldOuvert),
    ]) {
      testWidgets('dans un article, ${ferme.nom}', (t) async {
        await ouvrir(t, ferme);
        await lireLeLong(t);
        final texte = find.byType(ArticleHtml);
        String ligne() {
          final haut = t
              .getTopLeft(
                find
                    .ancestor(of: texte, matching: find.byType(Scrollbar))
                    .first,
              )
              .dy;
          return enHaut(t, texte, RegExp(r'Paragraphe \d+'), haut);
        }

        for (var i = 0; i < 12; i++) {
          await t.drag(find.byType(CustomScrollView), const Offset(0, -500));
          await t.pumpAndSettle();
        }
        final avant = ligne();
        expect(avant, isNot('Paragraphe 0'));
        for (var i = 0; i < 3; i++) {
          prendre(t, ouvert);
          await t.pumpAndSettle();
          expect(ligne(), avant);
          prendre(t, ferme);
          await t.pumpAndSettle();
          expect(ligne(), avant);
        }
      });

      testWidgets('dans le journal, ${ferme.nom}', (t) async {
        await ouvrir(t, ferme);
        await ouvrirToutLeJournal(t);
        final liste = laPage();
        for (var i = 0; i < 14; i++) {
          await t.drag(liste, const Offset(0, -500));
          await t.pumpAndSettle();
        }
        String ligne() =>
            enHaut(t, liste, RegExp(r'^Article \d+'), t.getTopLeft(liste).dy);
        int numero() => int.parse(ligne().split(' ').last);
        final avant = numero();
        expect(avant, greaterThan(5));
        for (var i = 0; i < 3; i++) {
          prendre(t, ouvert);
          await t.pumpAndSettle();
          // Deux articles par ligne : le nôtre est l'un des deux. Un titre déjà
          // à moitié sorti de l'écran peut laisser voir le suivant.
          expect(numero(), inInclusiveRange(avant - 1, avant + 1));
          prendre(t, ferme);
          await t.pumpAndSettle();
          expect(numero(), inInclusiveRange(avant - 1, avant + 1));
        }
      });
    }

    testWidgets('au début d’un article, on reste au début', (t) async {
      await ouvrir(t, Forme.duoFerme);
      await lireLeLong(t);
      prendre(t, Forme.duoOuvert);
      await t.pumpAndSettle();
      expect(
        find.textContaining('Paragraphe 0.', findRichText: true).hitTestable(),
        findsWidgets,
      );
      expect(find.textContaining('Article 0,').hitTestable(), findsWidgets);
    });
  });

  group('déplier pendant qu’on lit un article, puis revenir', () {
    for (final (ferme, ouvert) in const [
      (Forme.duoFerme, Forme.duoOuvert),
      (Forme.foldFerme, Forme.foldOuvert),
    ]) {
      testWidgets('la pause s’étale sur ses deux pages, ${ferme.nom}', (
        t,
      ) async {
        await ouvrir(t, ferme);
        await choisirDuree(t, '5 min');
        await t.tap(find.byType(ArticleImage).hitTestable().first);
        await t.pumpAndSettle();
        for (final f in [ouvert, ferme, ouvert]) {
          prendre(t, f);
          await t.pumpAndSettle();
        }
        await t.tap(find.byType(BackButton));
        await t.pumpAndSettle();
        final edition = find.text('Édition du soir').hitTestable();
        expect(t.getTopLeft(edition).dx, greaterThan(ouvert.taille.width / 2));
        expect(t.getSize(edition).height, lessThan(40));
        expect(
          t.getSize(find.byType(JournalPlie)).width,
          greaterThan(ouvert.taille.width / 3),
        );
      });

      testWidgets('le dernier titre de la une revient en haut, ${ferme.nom}', (
        t,
      ) async {
        await ouvrir(t, ferme);
        await ouvrirToutLeJournal(t);
        final titre = find.textContaining('Article 5,');
        while (titre.hitTestable().evaluate().isEmpty) {
          await t.drag(laPage(), const Offset(0, -100));
          await t.pumpAndSettle();
        }
        await t.tap(titre.hitTestable());
        await t.pumpAndSettle();
        prendre(t, ouvert);
        await t.pumpAndSettle();
        await t.tap(find.byType(BackButton));
        await t.pumpAndSettle();
        // Ouvert, la une et ses cinq titres ne font qu'une ligne : c'est bien
        // le titre qu'on vise, pas le haut de cette ligne.
        expect(t.getTopLeft(titre).dy, inInclusiveRange(60, 290));
      });

      // Le début du journal, puis bien plus bas ; le premier titre visible,
      // puis le dernier.
      for (final (gestes, rang) in const [(0, 0), (0, 1), (14, 0), (14, 1)]) {
        testWidgets('on retrouve l’article touché, ${ferme.nom}, '
            '$gestes gestes, titre ${rang + 1}', (t) async {
          await ouvrir(t, ferme);
          await ouvrirToutLeJournal(t);
          for (var i = 0; i < gestes; i++) {
            await t.drag(laPage(), const Offset(0, -500));
            await t.pumpAndSettle();
          }
          final visibles = find
              .textContaining(RegExp(r'^Article \d+,'))
              .hitTestable()
              .evaluate()
              .map((e) => (e.widget as Text).data!)
              .toList();
          final article = find.text(rang == 0 ? visibles.first : visibles.last);
          await t.tap(article.hitTestable().first);
          await t.pumpAndSettle();
          for (final (f, retour) in [(ouvert, ferme), (ferme, ouvert)]) {
            prendre(t, f);
            await t.pumpAndSettle();
            await t.tap(find.byType(BackButton));
            await t.pumpAndSettle();
            expect(article.hitTestable(), findsWidgets, reason: f.nom);
            // Sur l'autre forme aussi, sans rouvrir l'article.
            prendre(t, retour);
            await t.pumpAndSettle();
            expect(article.hitTestable(), findsWidgets, reason: retour.nom);
            await t.tap(article.hitTestable().first);
            await t.pumpAndSettle();
          }
        });
      }
    }
  });

  group('le fondu des images', () {
    Future<ui.Image> image(WidgetTester t) async =>
        (await t.runAsync(() => createTestImage(width: 4, height: 4)))!;

    double opacite(WidgetTester t) => t
        .widget<FadeTransition>(
          find.descendant(
            of: find.byType(ImageFondue),
            matching: find.byType(FadeTransition),
          ),
        )
        .opacity
        .value;

    Widget ecran(ImageProvider p, {bool calme = false}) => MediaQuery(
      data: MediaQueryData(disableAnimations: calme),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: ImageFondue(image: p),
      ),
    );

    testWidgets('elles se révèlent en moins d’une demi-seconde', (t) async {
      final p = _Attendue();
      await t.pumpWidget(ecran(p));
      expect(opacite(t), 0);
      p.arriver(await image(t));
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(opacite(t), inExclusiveRange(0, 1));
      await t.pump(const Duration(milliseconds: 400));
      expect(opacite(t), 1);
    });

    testWidgets('sans fondu si le téléphone réduit les animations', (t) async {
      final p = _Attendue();
      await t.pumpWidget(ecran(p, calme: true));
      p.arriver(await image(t));
      await t.pump();
      await t.pump();
      expect(opacite(t), 1);
    });

    testWidgets('déjà en mémoire, l’image est là tout de suite', (t) async {
      final p = _Attendue()..arriver(await image(t));
      await t.pumpWidget(ecran(p));
      expect(opacite(t), 1);
    });

    testWidgets('en changeant de taille, elle ne repasse pas par le vide', (
      t,
    ) async {
      final petite = _Attendue()..arriver(await image(t));
      await t.pumpWidget(ecran(petite));
      final grande = _Attendue();
      await t.pumpWidget(ecran(grande));
      await t.pump(const Duration(milliseconds: 50));
      expect(opacite(t), 1);
      expect(t.widget<RawImage>(find.byType(RawImage)).image, isNotNull);
    });
  });
}

/// Une image qui arrive quand on le décide.
class _Attendue extends ImageProvider<_Attendue> {
  final _flux = _Flux();

  void arriver(ui.Image image) => _flux.poser(ImageInfo(image: image));

  @override
  Future<_Attendue> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Attendue key, ImageDecoderCallback decode) =>
      _flux;
}

class _Flux extends ImageStreamCompleter {
  void poser(ImageInfo image) => setImage(image);
}
