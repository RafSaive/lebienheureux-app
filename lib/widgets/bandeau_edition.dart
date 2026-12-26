import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../ecoute/ecoute_controller.dart';
import '../state/edition_controller.dart';
import '../state/horloge.dart';
import '../theme.dart';
import '../util/dates.dart';
import 'touche.dart';

/// « L'édition à écouter · 48 min » : une ligne, un bouton, et la journée est
/// racontée. Rien ne s'affiche les jours où il n'y a pas d'édition lue.
class BandeauEdition extends StatelessWidget {
  const BandeauEdition({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<EditionController>();
    final edition = c.edition;
    if (edition == null) return const SizedBox.shrink();
    final enLecture = c.enCours && context.watch<EcouteController>().enLecture;
    final e = context.encres;
    final n = c.articles.length;
    final jour = jourRelatif(edition.jour, context.watch<Horloge>().maintenant);
    final (titre, texte) = switch (c) {
      _ when enLecture => ('L’édition vous parle', 'Toucher pour la pause'),
      _ when c.enCours => ('L’édition est en pause', 'Toucher pour reprendre'),
      _ when c.entendue => (
        'Vous avez tout entendu',
        'Toucher pour réécouter l’édition',
      ),
      EditionController(reprise: final r) when r > 0 => (
        'Reprendre l’édition',
        'Vous en étiez au sujet ${r + 1} sur $n',
      ),
      _ => (
        'Écouter l’édition ${jour == 'aujourd’hui' ? 'du jour' : 'd’$jour'}',
        '$n sujets, ${c.minutes} min, présentés par Estelle',
      ),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: e.papierCreux,
        child: Row(
          children: [
            Expanded(
              child: Touche(
                onTap: () {
                  HapticFeedback.lightImpact();
                  c.basculer();
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 9, 4, 9),
                  child: Row(
                    children: [
                      Icon(
                        enLecture
                            ? Icons.pause_circle_filled_rounded
                            : Icons.play_circle_fill_rounded,
                        size: 38,
                        color: e.rouge,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(titre, style: context.typo.bouton),
                            const SizedBox(height: 1),
                            Text(texte, style: context.typo.credit),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'L’écouter en voiture',
              icon: Icon(Icons.directions_car_outlined, color: e.encreDoux),
              onPressed: () => montrerVoiture(context),
            ),
          ],
        ),
      ),
    );
  }
}

/// Comment l'édition s'écoute dans une voiture, selon le téléphone.
void montrerVoiture(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) {
    final android = defaultTargetPlatform == TargetPlatform.android;
    final typo = context.typo;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('En voiture', style: typo.titreUne),
            const SizedBox(height: 10),
            for (final phrase in [
              if (android)
                'Dans Android Auto, ouvrez Le Bien Heureux : l’édition est la '
                    'première ligne.'
              else ...[
                'Dites « Dis Siri, écoute Le Bien Heureux », ou lancez '
                    'l’édition ici avant de démarrer.',
                'Pour qu’elle parte toute seule : dans l’app Raccourcis, '
                    'onglet Automatisation, choisissez « CarPlay » ou '
                    '« Bluetooth », puis « Écouter l’édition ».',
                'Le widget « L’édition à écouter » s’affiche aussi dans '
                    'CarPlay.',
              ],
              'Au volant, « piste suivante » saute au sujet suivant.',
              'Les sujets les plus importants passent d’abord. Coupez le '
                  'moteur quand vous voulez : au retour, l’édition reprend au '
                  'sujet où vous l’aviez laissée.',
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(phrase, style: typo.corps),
              ),
          ],
        ),
      ),
    );
  },
);
