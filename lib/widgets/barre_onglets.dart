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

  /// Le blanc à garder de chaque côté d'un nom.
  static const double _blanc = 1;

  /// La taille des noms dans [place], la même pour tous : celle que demande le
  /// lecteur, jusqu'à une limite. Un nom trop long passe à la ligne ; les mots
  /// restent entiers, à cinq de front sur un petit téléphone aussi.
  ({TextScaler echelle, int lignes}) _taille(
    BuildContext context,
    TextStyle style,
    double place,
  ) {
    final voulue = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: grands ? 1.5 : 1.3);
    double largeur(Iterable<String> textes, TextScaler echelle) {
      var max = 0.0;
      for (final t in textes) {
        final p = TextPainter(
          text: TextSpan(text: t, style: style),
          textDirection: Directionality.of(context),
          textScaler: echelle,
          maxLines: 1,
        )..layout();
        max = math.max(max, p.width);
        p.dispose();
      }
      return max;
    }

    final libre = place - 2 * _blanc;

    /// Rétrécit juste ce qu'il faut pour que [textes] tiennent. Une police ne
    /// grandit pas tout à fait en proportion : on mesure deux fois.
    TextScaler tenir(Iterable<String> textes) {
      var facteur = libre / largeur(textes, TextScaler.noScaling);
      final l = largeur(textes, voulue.clamp(maxScaleFactor: facteur));
      if (l > libre) facteur *= libre / l;
      return voulue.clamp(maxScaleFactor: math.max(0.5, facteur));
    }

    final noms = [for (final o in onglets) o.nom];
    // Deux points sur cent ne se voient pas : une seule ligne reste préférable.
    if (largeur(noms, voulue) * 0.98 <= libre) {
      return (echelle: tenir(noms), lignes: 1);
    }
    return (echelle: tenir(noms.expand((n) => n.split(' '))), lignes: 2);
  }

  List<Widget> _boutons(BuildContext context, double place) {
    // Tout est dit ici, « texte en gras » du téléphone compris : ce qu'on mesure
    // est ce qui s'affiche.
    final style = context.typo.bouton.copyWith(
      fontSize: grands ? 14.5 : 12.5,
      letterSpacing: 0,
      fontWeight: MediaQuery.boldTextOf(context) ? FontWeight.bold : null,
    );
    final (:echelle, :lignes) = _taille(context, style, place);
    return [
      for (final o in onglets)
        _Bouton(
          onglet: o,
          actif: o.cle == choisi,
          grand: grands,
          style: style,
          echelle: echelle,
          lignes: lignes,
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
          bottom: false,
          minimum: EdgeInsets.only(bottom: blancDuBas(context)),
          child: LayoutBuilder(
            builder: (context, c) => Row(
              crossAxisAlignment: CrossAxisAlignment.start,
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
    required this.lignes,
    required this.onTap,
  });

  final Onglet onglet;
  final bool actif;
  final bool grand;
  final TextStyle style;
  final TextScaler echelle;
  final int lignes;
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
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: actif ? couleur : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          padding: grand
              ? const EdgeInsets.symmetric(vertical: 7)
              : const EdgeInsets.only(top: 3, bottom: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Toute la largeur répond au doigt, en bas comme sur le côté.
              const SizedBox(width: double.infinity),
              Icon(
                actif ? onglet.choisi : onglet.icone,
                color: couleur,
                size: grand ? 32 : 22,
              ),
              const SizedBox(height: 1),
              Text(
                onglet.nom,
                maxLines: lignes,
                textAlign: TextAlign.center,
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
