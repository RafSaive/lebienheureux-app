import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../ecoute/ecoute_controller.dart';
import '../models/secours.dart';
import '../state/feed_controller.dart';
import '../state/horloge.dart';
import '../state/pause_controller.dart';
import '../state/reglages.dart';
import '../theme.dart';
import '../util/dates.dart';
import '../widgets/barre_ecoute.dart';
import '../widgets/ecran.dart';
import '../widgets/journal_bits.dart';
import '../widgets/mise_en_page.dart';
import 'pause_view.dart';
import 'secours_view.dart';

/// Le premier onglet du grand confort : un gros bouton, et le journal parle.
class EcouterView extends StatelessWidget {
  const EcouterView({super.key, required this.onRefresh});

  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final horloge = context.watch<Horloge>();
    final ecoute = context.watch<EcouteController>();
    final controleur = context.watch<PauseController>();
    final pause = controleur.pause;
    final auProgramme =
        !ecoute.active && pause != null && pause.articles.isNotEmpty;
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: DoublePage(
        nom: 'ecouter',
        haut: 0,
        debut: [
          Folio(dateLongue(horloge.maintenant)),
          const SizedBox(height: 20),
          if (ecoute.active)
            const _EnCours()
          else if (pause == null)
            _PasDeJournal(onRefresh: onRefresh)
          else if (!auProgramme)
            const _ToutEcoute()
          else if (controleur.finie) ...[
            const _ToutEcoute('S’il vous reste du temps, on peut continuer.'),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: controleur.encore,
              child: const Text('Encore une pause'),
            ),
          ] else ...[
            Text('Écouter le journal', style: context.typo.titrePage),
            const SizedBox(height: 14),
            const ChoixDuree(),
            const SizedBox(height: 14),
            BoutonEcouterPause(pause: pause, plein: true),
          ],
        ],
        suite: [
          if (auProgramme) ...[
            const Etiquette(label: 'Au programme'),
            for (final (i, a) in pause.articles.indexed)
              LigneLien(
                icone: controleur.ouvert(a)
                    ? Icons.check_rounded
                    : Icons.play_arrow_rounded,
                titre: a.title,
                chevron: false,
                onTap: () =>
                    ecoute.ecouter(pause.articles, depuis: i, choisi: true),
              ),
          ],
          if (context.watch<Reglages>().procheNumero.isNotEmpty) ...[
            const SizedBox(height: 26),
            const BoutonGeste(GesteSecours.proche),
          ],
        ],
      ),
    );
  }
}

/// L'article à l'oreille, avec trois commandes impossibles à rater.
class _EnCours extends StatelessWidget {
  const _EnCours();

  @override
  Widget build(BuildContext context) {
    final ecoute = context.watch<EcouteController>();
    final e = context.encres;
    final plusieurs = ecoute.file.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (plusieurs)
          Text(
            'ARTICLE ${ecoute.rang + 1} SUR ${ecoute.file.length}',
            style: context.typo.signe,
          ),
        const SizedBox(height: 6),
        Text(ecoute.article?.title ?? '', style: context.typo.titrePage),
        if (ecoute.absents > 0) ...[
          const SizedBox(height: 8),
          Text(
            ecoute.absents == 1
                ? 'Un article de cette pause n’est pas encore enregistré.'
                : '${ecoute.absents} articles de cette pause ne sont pas '
                      'encore enregistrés.',
            style: context.typo.note,
          ),
        ],
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            if (plusieurs)
              IconButton(
                tooltip: 'Article précédent',
                icon: const Icon(Icons.skip_previous_rounded, size: 52),
                onPressed: ecoute.precedent,
              ),
            BoutonLecture(taille: 92, couleur: e.rouge),
            if (plusieurs)
              IconButton(
                tooltip: 'Article suivant',
                icon: const Icon(Icons.skip_next_rounded, size: 52),
                onPressed: ecoute.suivant,
              ),
          ],
        ),
        const SizedBox(height: 24),
        OutlinedButton(
          onPressed: () => montrerEcoute(context),
          child: const Text('Plus lent, plus vite, minuterie'),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: ecoute.arreter,
          child: const Text('Arrêter l’écoute'),
        ),
      ],
    );
  }
}

/// Le journal n'est pas là : il arrive, ou le réseau manque.
class _PasDeJournal extends StatelessWidget {
  const _PasDeJournal({required this.onRefresh});

  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final feed = context.watch<FeedController>();
    return feed.loading
        ? const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          )
        : CapybaraMessage(
            title: 'Pas de réseau dans la pièce ?',
            text:
                '${feed.error ?? ''}\n'
                        'Le journal arrive dès que la connexion revient.'
                    .trim(),
            action: 'Réessayer',
            onAction: onRefresh,
          );
  }
}

class _ToutEcoute extends StatelessWidget {
  const _ToutEcoute([this.texte = 'Le prochain journal arrive bientôt.']);

  final String texte;

  @override
  Widget build(BuildContext context) =>
      MotDuCapybara(titre: 'Vous avez tout écouté.', texte: texte);
}
