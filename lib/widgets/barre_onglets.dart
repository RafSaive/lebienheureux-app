import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';
import 'mise_en_page.dart';

/// Un onglet du bas : sa clé, son nom, son dessin.
typedef Onglet = ({String cle, String nom, IconData icone, IconData choisi});

/// Les onglets du bas, sous un filet, comme le pied d'une page. Sur un pliant
/// ouvert, ou sur l'iPhone Duo, ils passent sur le côté : [cote].
class BarreOnglets extends StatelessWidget {
  const BarreOnglets({
    super.key,
    required this.onglets,
    required this.choisi,
    required this.onChoix,
    this.grands = false,
    this.cote,
  });

  final List<Onglet> onglets;
  final String choisi;
  final ValueChanged<String> onChoix;

  /// Grand confort : icônes et noms plus grands.
  final bool grands;

  /// Le côté où les ranger, l'un sous l'autre ; null en bas.
  final Cote? cote;

  /// L'agrandissement qui laisse chaque nom entier dans [place], le même pour
  /// tous : jusqu'à cinq noms côte à côte, sur un petit téléphone aussi.
  TextScaler _echelle(BuildContext context, TextStyle style, double place) {
    var largeur = 0.0;
    for (final o in onglets) {
      final nom = TextPainter(
        text: TextSpan(text: o.nom, style: style),
        textDirection: Directionality.of(context),
        maxLines: 1,
      )..layout();
      largeur = math.max(largeur, nom.width);
      nom.dispose();
    }
    return MediaQuery.textScalerOf(context).clamp(
      maxScaleFactor: math.min(
        grands ? 1.5 : 1.3,
        math.max(0.5, (place - 2 * _blanc) / largeur),
      ),
    );
  }

  /// De chaque côté d'un nom.
  static const double _blanc = 3;

  List<Widget> _boutons(BuildContext context, double place) {
    final style = context.typo.bouton.copyWith(fontSize: grands ? 14.5 : 12.5);
    final echelle = _echelle(context, style, place);
    return [
      for (final o in onglets)
        _Bouton(
          onglet: o,
          actif: o.cle == choisi,
          grand: grands,
          style: style,
          echelle: echelle,
          onTap: () {
            HapticFeedback.selectionClick();
            onChoix(o.cle);
          },
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    if (cote case final cote?) {
      return LayoutBuilder(
        builder: (context, c) => ColonneCommandes(
          cote: cote,
          bas: _boutons(context, c.maxWidth - ColonneCommandes.ecartDuBord),
        ),
      );
    }
    return Material(
      color: e.papier,
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: e.filet)),
        ),
        child: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (context, c) => Row(
              children: [
                for (final b in _boutons(context, c.maxWidth / onglets.length))
                  Expanded(child: b),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Bouton extends StatelessWidget {
  const _Bouton({
    required this.onglet,
    required this.actif,
    required this.grand,
    required this.style,
    required this.echelle,
    required this.onTap,
  });

  final Onglet onglet;
  final bool actif;
  final bool grand;
  final TextStyle style;
  final TextScaler echelle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    final couleur = !actif
        ? e.encrePale
        : e.nuit
        ? e.jaune
        : e.rouge;
    return Semantics(
      button: true,
      selected: actif,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: grand ? 10 : 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Toute la largeur répond au doigt, en bas comme sur le côté.
              const SizedBox(width: double.infinity),
              Icon(
                actif ? onglet.choisi : onglet.icone,
                color: couleur,
                size: grand ? 34 : 25,
              ),
              const SizedBox(height: 3),
              Text(
                onglet.nom,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: echelle,
                style: style.copyWith(color: couleur),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
