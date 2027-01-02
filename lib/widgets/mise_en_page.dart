import 'dart:math' as math;
import 'dart:ui' show DisplayFeatureType;

import 'package:flutter/material.dart';

import '../theme.dart';
import 'en_tete.dart';

/// La forme de l'écran : un téléphone, un pliant ouvert ou fermé, une tablette.
///
/// Rien ici ne reconnaît un modèle. On regarde la place, le pli s'il est
/// annoncé, et la colonne que l'iPhone Duo garde sur le côté pour l'heure et la
/// caméra.

/// Marge d'une page.
const double _marge = 16;

/// Le blanc entre deux pages en regard : rien d'écrit sous le pli.
const double _gouttiere = 40;

/// Largeur des commandes rangées sur le côté, celle de l'iPhone Duo.
const double _colonne = 84;

/// En dessous, une page est trop étroite pour qu'on en montre deux.
const double _pageMin = 310;

/// Sous cette hauteur, c'est un téléphone couché : une seule page.
const double _hauteurMin = 480;

enum Cote { gauche, droite }

/// Le côté où le système range l'heure et la caméra, null s'il les laisse en
/// haut. Un téléphone couché a la même marge des deux côtés : rien à y mettre.
Cote? colonneDuSysteme(BuildContext context) {
  final p = MediaQuery.paddingOf(context);
  final ecart = p.right - p.left;
  if (ecart.abs() < 60) return null;
  return ecart > 0 ? Cote.droite : Cote.gauche;
}

/// Le côté où ranger les onglets, null s'ils restent en bas : dans la colonne
/// du système, ou à droite d'un grand écran plus large que haut.
Cote? coteDesOnglets(BuildContext context) {
  final t = MediaQuery.sizeOf(context);
  final grand = t.width >= 840 && t.width > t.height && t.height >= _hauteurMin;
  return colonneDuSysteme(context) ?? (grand ? Cote.droite : null);
}

/// Le corps d'un écran, à l'abri des bords : dessous, [MediaQuery] ne donne plus
/// que la place vraiment libre. [colonne] se range du côté [cote].
///
/// Un écran caché derrière un autre garde ses mesures : Flutter le reconstruit,
/// mais ne lui donne sa nouvelle place qu'à son retour. Composer deux pages dans
/// la largeur d'un téléphone fermé laisserait celle de droite sans un point.
class Cadre extends StatefulWidget {
  const Cadre({super.key, required this.child, this.cote, this.colonne})
    : assert(cote == null || colonne != null);

  final Widget child;
  final Cote? cote;
  final Widget? colonne;

  @override
  State<Cadre> createState() => _CadreState();
}

class _CadreState extends State<Cadre> {
  MediaQueryData? _mesures;

  @override
  Widget build(BuildContext context) {
    final Cadre(:cote, :colonne, :child) = widget;
    final actuelles = MediaQuery.of(context);
    final mq = TickerMode.valuesOf(context).enabled
        ? _mesures = actuelles
        : _mesures ??= actuelles;
    double bord(Cote c, double marge) =>
        cote == c ? math.max(marge, _colonne) : marge;
    final gauche = bord(Cote.gauche, mq.padding.left);
    final droite = bord(Cote.droite, mq.padding.right);
    final (pli, blanc) = _chercherPli(mq);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(width: gauche, child: cote == Cote.gauche ? colonne : null),
        Expanded(
          child: MediaQuery(
            data: mq
                .removePadding(removeLeft: true, removeRight: true)
                .copyWith(
                  size: Size(
                    math.max(0, mq.size.width - gauche - droite),
                    mq.size.height,
                  ),
                ),
            child: _Pli(milieu: pli - gauche, blanc: blanc, child: child),
          ),
        ),
        SizedBox(width: droite, child: cote == Cote.droite ? colonne : null),
      ],
    );
  }

  /// Android annonce son pli. L'iPhone Duo se plie au milieu, et c'est aussi là
  /// que deux pages se séparent le mieux.
  static (double, double) _chercherPli(MediaQueryData mq) {
    for (final f in mq.displayFeatures) {
      final pli =
          f.type == DisplayFeatureType.fold ||
          f.type == DisplayFeatureType.hinge;
      if (pli && f.bounds.height > f.bounds.width) {
        return (f.bounds.center.dx, math.max(_gouttiere, f.bounds.width + 16));
      }
    }
    return (mq.size.width / 2, _gouttiere);
  }
}

/// Où passe le pli dans la place libre.
class _Pli extends InheritedWidget {
  const _Pli({required this.milieu, required this.blanc, required super.child});

  final double milieu;
  final double blanc;

  @override
  bool updateShouldNotify(_Pli avant) =>
      avant.milieu != milieu || avant.blanc != blanc;
}

/// Les deux pages du journal ouvert, de part et d'autre du pli.
typedef DeuxPages = ({double gauche, double blanc, double droite});

/// Null quand l'écran n'a la place que d'une page, ou quand le lecteur a
/// demandé de très grands caractères : ils ont besoin de toute la largeur.
DeuxPages? deuxPages(BuildContext context) {
  final pli = context.dependOnInheritedWidgetOfExactType<_Pli>();
  if (pli == null) return null;
  final t = MediaQuery.sizeOf(context);
  if (t.height < _hauteurMin) return null;
  if (MediaQuery.textScalerOf(context).scale(10) > 13) return null;
  final gauche = pli.milieu - pli.blanc / 2 - _marge;
  final droite = t.width - pli.milieu - pli.blanc / 2 - _marge;
  if (math.min(gauche, droite) < _pageMin) return null;
  return (gauche: gauche, blanc: pli.blanc, droite: droite);
}

/// La même question pour la barre du haut, qui prend tout l'écran : un titre
/// centré tomberait sur le pli.
bool deuxPagesDeLarge(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= 2 * (_pageMin + _marge) + _gouttiere;

/// Marge des colonnes de l'app : 16 points sur un téléphone, une colonne de
/// lecture centrée sur une tablette.
double margeLaterale(BuildContext context) {
  final libre =
      MediaQuery.sizeOf(context).width -
      MediaQuery.paddingOf(context).horizontal;
  return math.max(_marge, (libre - 680) / 2);
}

/// La même, pour une page qui sait se mettre en deux.
double margeDePage(BuildContext context) =>
    deuxPages(context) == null ? margeLaterale(context) : _marge;

/// Deux blocs en regard, un par page.
class EnRegard extends StatelessWidget {
  const EnRegard({super.key, required this.gauche, required this.droite});

  final Widget gauche;
  final Widget droite;

  @override
  Widget build(BuildContext context) {
    final pages = deuxPages(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (pages == null)
          Expanded(child: gauche)
        else
          SizedBox(width: pages.gauche, child: gauche),
        SizedBox(width: pages?.blanc ?? _gouttiere),
        Expanded(child: droite),
      ],
    );
  }
}

/// Des blocs l'un sous l'autre ; [suite] passe sur la page de droite quand le
/// journal est ouvert.
class EnDeux extends StatelessWidget {
  const EnDeux({super.key, required this.debut, this.suite = const []});

  final List<Widget> debut;
  final List<Widget> suite;

  @override
  Widget build(BuildContext context) => deuxPages(context) == null
      ? _page([...debut, ...suite])
      : EnRegard(gauche: _page(debut), droite: _page(suite));

  static Widget _page(List<Widget> enfants) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: enfants,
  );
}

/// Le blanc sous les commandes du bas. L'iPhone en réserve plus que son trait
/// d'accueil n'en occupe : on s'arrête juste au-dessus du trait.
double blancDuBas(BuildContext context) {
  final reserve = MediaQuery.paddingOf(context).bottom;
  return Theme.of(context).platform == TargetPlatform.iOS
      ? math.min(reserve, 20)
      : reserve;
}

/// Une page qui défile. Quand le journal est ouvert, [suite] passe sur la page
/// de droite au lieu de suivre [debut].
class DoublePage extends StatefulWidget {
  const DoublePage({
    super.key,
    required this.nom,
    required this.debut,
    required this.suite,
    this.haut = 22,
    this.marge,
    this.bas = 32,
    this.enTete = false,
    this.jour,
    this.defilement,
  });

  /// Pour retrouver l'endroit où l'on était en revenant sur l'onglet.
  final String nom;
  final List<Widget> debut;
  final List<Widget> suite;
  final double haut;
  final double? marge;
  final double bas;

  /// Commence par l'en-tête du journal, au même endroit que sur la couverture ;
  /// [jour] pour un ancien numéro.
  final bool enTete;
  final DateTime? jour;

  /// Le défilement, s'il est commandé d'ailleurs.
  final ScrollController? defilement;

  @override
  State<DoublePage> createState() => _DoublePageState();
}

class _DoublePageState extends State<DoublePage> {
  ScrollController? _sien;
  ScrollController get _defilement =>
      widget.defilement ?? (_sien ??= ScrollController());
  (bool, double)? _forme;

  @override
  void dispose() {
    _sien?.dispose();
    super.dispose();
  }

  /// La page change de hauteur en se dépliant : on reste à la même hauteur
  /// relative.
  void _garderSaPlace() {
    if (!_defilement.hasClients) return;
    final p = _defilement.position;
    if (p.maxScrollExtent <= 0 || p.pixels <= 0) return;
    final part = (p.pixels / p.maxScrollExtent).clamp(0.0, 1.0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_defilement.hasClients) {
        _defilement.jumpTo(part * _defilement.position.maxScrollExtent);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ouvert = deuxPages(context) != null;
    final forme = (ouvert, MediaQuery.textScalerOf(context).scale(16));
    if (_forme != null && _forme != forme) _garderSaPlace();
    _forme = forme;
    final enTete = widget.enTete;
    final marge =
        widget.marge ??
        (enTete && !ouvert ? margeDEnTete(context) : margeDePage(context));
    final debut = [
      if (enTete) ...[
        EnTete(jour: widget.jour),
        SizedBox(height: math.min(widget.haut, 10)),
      ],
      ...widget.debut,
    ];
    return ListView(
      key: PageStorageKey(widget.nom),
      controller: _defilement,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        marge,
        enTete ? 0 : widget.haut,
        marge,
        widget.bas,
      ),
      children: ouvert
          ? [EnDeux(debut: debut, suite: widget.suite)]
          : [...debut, ...widget.suite],
    );
  }
}

/// Les commandes rangées sur le côté : [haut] sous l'heure et la caméra, [bas]
/// à portée de pouce.
class ColonneCommandes extends StatelessWidget {
  const ColonneCommandes({
    super.key,
    required this.cote,
    this.haut = const [],
    this.bas = const [],
  });

  final Cote cote;
  final List<Widget> haut;
  final List<Widget> bas;

  /// Sous l'heure et l'anneau du réseau, qui finissent à 151 points sur
  /// l'iPhone Duo fermé.
  static const double _sousLHeure = 160;

  /// L'heure n'est pas au milieu de la colonne, elle s'écarte du bord de
  /// l'écran : les commandes s'alignent sur elle.
  static const double ecartDuBord = 12;

  @override
  Widget build(BuildContext context) {
    final trait = BorderSide(color: context.encres.filet);
    final bord = colonneDuSysteme(context) == null ? 0.0 : ecartDuBord;
    return Material(
      color: context.encres.papier,
      shape: Border(
        left: cote == Cote.droite ? trait : BorderSide.none,
        right: cote == Cote.gauche ? trait : BorderSide.none,
      ),
      child: SafeArea(
        left: false,
        right: false,
        child: Padding(
          padding: EdgeInsets.only(
            left: cote == Cote.gauche ? bord : 0,
            right: cote == Cote.droite ? bord : 0,
          ),
          child: Column(
            children: [
              if (haut.isNotEmpty) const SizedBox(height: _sousLHeure),
              ...haut,
              const Spacer(),
              ...bas,
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}
