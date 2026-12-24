import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// Un onglet du bas : sa clé, son nom, son dessin.
typedef Onglet = ({String cle, String nom, IconData icone, IconData choisi});

/// Les onglets du bas, sous un filet, comme le pied d'une page.
class BarreOnglets extends StatelessWidget {
  const BarreOnglets({
    super.key,
    required this.onglets,
    required this.choisi,
    required this.onChoix,
    this.grands = false,
  });

  final List<Onglet> onglets;
  final String choisi;
  final ValueChanged<String> onChoix;

  /// Grand confort : icônes et noms plus grands.
  final bool grands;

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    // Au-delà, quatre noms ne tiennent plus côte à côte.
    final echelle = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: grands ? 1.5 : 1.3);
    return Material(
      color: e.papier,
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: e.filet)),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              for (final o in onglets)
                Expanded(
                  child: _Bouton(
                    onglet: o,
                    actif: o.cle == choisi,
                    grand: grands,
                    echelle: echelle,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onChoix(o.cle);
                    },
                  ),
                ),
            ],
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
    required this.echelle,
    required this.onTap,
  });

  final Onglet onglet;
  final bool actif;
  final bool grand;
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
                style: context.typo.bouton.copyWith(
                  fontSize: grand ? 14.5 : 12.5,
                  color: couleur,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
