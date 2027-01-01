import 'package:flutter/material.dart';

import '../state/dossiers_controller.dart';
import '../theme.dart';
import 'journal_bits.dart';
import 'touche.dart';

/// Carte d'un dossier : papier creux, filet rouge en tête, compteur chiffré,
/// nombre d'épisodes et éventuelle pastille de nouveauté.
class CarteDossier extends StatelessWidget {
  const CarteDossier({
    super.key,
    required this.dossier,
    required this.onTap,
    this.nouvelEpisode = false,
    this.noteNouveautes,
    this.action,
    this.etendre = false,
  });

  final Dossier dossier;
  final VoidCallback onTap;

  /// Affiche la pastille « NOUVEL ÉPISODE » (épisode récent ou non encore vu).
  final bool nouvelEpisode;

  /// Phrase de détail (« 2 nouveaux épisodes depuis votre visite »).
  final String? noteNouveautes;

  /// Bouton optionnel rangé sous la carte (ex. « Suivre » dans l'onglet Dossiers).
  final Widget? action;

  /// Dans un bandeau horizontal à hauteur égale, pousse le pied de carte en bas.
  final bool etendre;

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    final typo = context.typo;
    final d = dossier;
    final pastille = nouvelEpisode || d.nouveauxEpisodes > 0
        ? 'NOUVEL ÉPISODE'
        : d.nouveautes > 0
        ? 'MIS À JOUR'
        : null;
    final episodes = d.categorie.count == 1
        ? '1 épisode'
        : '${d.categorie.count} épisodes';

    final corps = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: etendre ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: etendre
          ? MainAxisAlignment.spaceBetween
          : MainAxisAlignment.start,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (pastille != null) ...[
              PastilleRouge(pastille),
              const SizedBox(height: 8),
            ],
            Text(d.nom, style: typo.titreCarte),
            if (d.categorie.compteur.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                d.categorie.compteur,
                style: typo.titreArticle.copyWith(
                  fontSize: 30,
                  height: 1.05,
                  fontWeight: FontWeight.w700,
                  color: e.rouge,
                ),
              ),
              if (d.categorie.compteurLegende.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(d.categorie.compteurLegende, style: typo.note),
              ],
            ],
            if (noteNouveautes != null) ...[
              const SizedBox(height: 8),
              Text(
                noteNouveautes!,
                style: typo.signe.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(
            children: [
              Expanded(child: Text(episodes, style: typo.credit)),
              Text(
                'Ouvrir ›',
                style: typo.signe.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ],
    );

    final zoneTap = Touche(
      onTap: onTap,
      splashColor: e.papier,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: corps,
      ),
    );

    return Material(
      color: e.papierCreux,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: e.rouge, width: 3),
            left: BorderSide(color: e.filet),
            right: BorderSide(color: e.filet),
            bottom: BorderSide(color: e.filet),
          ),
        ),
        child: action == null
            ? zoneTap
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  zoneTap,
                  Divider(height: 1, color: e.filet),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: action!,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
