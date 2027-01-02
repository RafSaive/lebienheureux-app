import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Le lecteur ouvre un article depuis une liste.
class ArticleTouche extends Notification {
  const ArticleTouche(this.id, this.tuile);

  final int id;

  /// Ce qu'il a touché.
  final BuildContext tuile;
}

/// Garde la place du lecteur quand l'écran se plie, se déplie ou se couche.
///
/// Une même ligne de texte n'est plus à la même hauteur quand la page change de
/// largeur. On retient donc l'élément qui était en haut de l'écran, et on y
/// revient une fois la page recomposée.
class GardePlace {
  GardePlace({
    required this.position,
    required this.racine,
    this.cleDe,
    this.rangDe,
    this.hauteurDe,
    this.sous,
  });

  final ScrollPosition? Function() position;

  /// Un objet dessiné qui contient la liste.
  final RenderObject? Function() racine;

  /// Quand les lignes elles-mêmes changent (une ou deux colonnes), ce qui
  /// reconnaît un élément d'une mise en page à l'autre.
  final Object? Function(int rang)? cleDe;
  final int? Function(Object cle)? rangDe;

  /// À quelle hauteur de [racine] se dessine un élément touché, null s'il n'est
  /// pas construit : une seule ligne peut en ranger plusieurs.
  final double? Function(Object cle)? hauteurDe;

  /// La hauteur d'un bandeau qui reste en haut de l'écran : la page se lit
  /// dessous.
  final double Function()? sous;
  double get _sous => sous?.call() ?? 0;

  static const _essaisMax = 12;

  /// Ce qui précède la liste : la photo et le titre d'un article.
  static const _entete = Object();

  Object? _cle;
  double _part = 0;

  /// Le blanc laissé au-dessus de l'élément retenu.
  double _ecart = 0;

  /// Vrai si cet élément a été touché, et pas seulement vu en haut de page.
  bool _touche = false;

  /// Où l'on s'est posé la dernière fois : tant que le lecteur n'a pas bougé,
  /// plier et déplier dix fois ramène à la même ligne.
  double? _pose;
  int _essais = 0;

  /// Vrai pendant qu'on cherche la ligne : ces sauts ne sont pas de la lecture.
  bool get enCours => _essais > 0;

  /// À appeler quand la largeur change, avant que la page se recompose.
  void garder() {
    if (!enCours) {
      final p = position();
      if (p == null || !p.hasPixels) return;
      if (_pose == null || (p.pixels - _pose!).abs() > 1) _retenir(p);
      if (_cle == null) return;
    }
    final lance = enCours;
    _essais = _essaisMax;
    if (!lance) WidgetsBinding.instance.addPostFrameCallback((_) => _revenir());
  }

  /// Retient ce que le lecteur vient de toucher : c'est là qu'il voudra revenir,
  /// même s'il plie ou déplie en lisant.
  void toucher(Object cle, BuildContext tuile) {
    final p = position();
    final liste = racine();
    final boite = tuile.findRenderObject();
    if (p == null || !p.hasPixels || liste == null) return;
    if (boite is! RenderBox || !boite.attached) return;
    _cle = cle;
    _touche = true;
    _part = 0;
    // Tout en haut, ou presque : ouvert, l'article peut être bien plus grand.
    _ecart = boite
        .localToGlobal(Offset.zero, ancestor: liste)
        .dy
        .clamp(_sous, p.viewportDimension / 4);
    _pose = p.pixels;
  }

  void _retenir(ScrollPosition p) {
    _cle = null;
    _pose = null;
    _ecart = _sous;
    _touche = false;
    if (p.pixels <= 4) return;
    final liste = _liste(racine());
    if (liste == null) return;
    final entete = liste.constraints.precedingScrollExtent;
    final haut = p.pixels + _sous - entete;
    if (haut < 0) {
      _cle = _entete;
      _part = p.pixels / entete;
      return;
    }
    for (var c = liste.firstChild; c != null; c = liste.childAfter(c)) {
      final debut = liste.childScrollOffset(c)!;
      if (debut + c.size.height <= haut) continue;
      final rang = liste.indexOf(c);
      final cle = cleDe == null ? rang : cleDe!(rang);
      // Un titre de rubrique, un filet : l'article qui suit.
      if (cle == null) continue;
      final part = c.size.height == 0
          ? 0.0
          : math.max(0.0, (haut - debut) / c.size.height);
      // Un article aux trois quarts sorti de l'écran : on lit déjà le suivant.
      if (cleDe != null && part > 0.75 && c != liste.lastChild) continue;
      _cle = cle;
      _part = part;
      return;
    }
  }

  void _revenir() {
    final p = position();
    final liste = _liste(racine());
    final cible = p == null || liste == null ? null : _cible(p, liste);
    if (p == null) {
      _essais = 0;
      return;
    }
    if (cible == null || (cible - p.pixels).abs() < 1 || --_essais == 0) {
      _essais = 0;
      _pose = p.pixels;
      return;
    }
    p.jumpTo(cible);
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _revenir())
      ..scheduleFrame();
  }

  double? _cible(ScrollPosition p, RenderSliverMultiBoxAdaptor liste) {
    if (_cle == _entete) return _part * liste.constraints.precedingScrollExtent;
    if (_touche) {
      if (hauteurDe?.call(_cle!) case final y?) {
        return (p.pixels + y - _ecart).clamp(
          p.minScrollExtent,
          p.maxScrollExtent,
        );
      }
    }
    final rang = rangDe == null ? _cle as int? : rangDe!(_cle!);
    return rang == null ? null : _viser(p, liste, rang);
  }

  /// La hauteur exacte si la ligne est construite, sinon une estimation d'après
  /// ses voisines.
  double? _viser(ScrollPosition p, RenderSliverMultiBoxAdaptor l, int rang) {
    final premier = l.firstChild;
    final dernier = l.lastChild;
    if (premier == null || dernier == null) return null;
    final avant = l.constraints.precedingScrollExtent;
    final debut = l.childScrollOffset(premier)!;
    final fin = l.childScrollOffset(dernier)! + dernier.size.height;
    final i = l.indexOf(premier);
    final j = l.indexOf(dernier);
    final moyenne = (fin - debut) / (j - i + 1);
    double y;
    if (rang < i) {
      y = debut - moyenne * (i - rang);
    } else if (rang > j) {
      y = fin + moyenne * (rang - j - 1);
    } else {
      RenderBox c = premier;
      while (l.indexOf(c) < rang) {
        c = l.childAfter(c)!;
      }
      y = l.childScrollOffset(c)! + _part * c.size.height;
    }
    return (avant + y - _ecart).clamp(p.minScrollExtent, p.maxScrollExtent);
  }

  static RenderSliverMultiBoxAdaptor? _liste(RenderObject? racine) {
    if (racine == null) return null;
    // Le bandeau des rubriques défile de côté : ce n'est pas la page.
    if (racine is RenderSliverMultiBoxAdaptor &&
        racine.constraints.axis == Axis.vertical) {
      return racine;
    }
    RenderSliverMultiBoxAdaptor? trouvee;
    racine.visitChildren((c) => trouvee ??= _liste(c));
    return trouvee;
  }
}
