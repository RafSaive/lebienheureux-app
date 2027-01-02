import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/horloge.dart';
import '../state/memoire.dart';
import '../theme.dart';
import '../util/dates.dart';
import '../widgets/ecran.dart';
import '../widgets/journal_bits.dart';
import '../widgets/tiles.dart';

/// « Vous l'aviez lu, il a changé » : les corrections et les suites des
/// articles ouverts sur ce téléphone.
class ChangementsScreen extends StatelessWidget {
  const ChangementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final memoire = context.watch<Memoire>();
    final changements = memoire.changements;
    return Ecran(
      titre: 'Mises à jour',
      onglet: 'journal',
      enfants: [
        const TitrePage('Vous l’aviez lu, il a changé'),
        if (changements.isEmpty)
          Text(
            'Rien n’a bougé dans les articles que vous avez lus.',
            style: context.typo.resume,
          ),
        for (final (i, c) in changements.indexed) ...[
          if (i > 0) const Filet(margin: 20),
          _CarteChangement(c),
        ],
        const Filet(margin: 24),
        Text(
          'Cette mémoire de lecture reste sur votre appareil. Le journal '
          'envoie à tout le monde la même liste d’articles modifiés, et l’app '
          'la compare ici : il ne sait pas lesquels vous avez lus.',
          style: context.typo.note,
        ),
      ],
    );
  }
}

class _CarteChangement extends StatelessWidget {
  const _CarteChangement(this.changement);

  final Changement changement;

  @override
  Widget build(BuildContext context) {
    final c = changement;
    final a = c.article;
    final typo = context.typo;
    final maintenant = context.read<Horloge>().maintenant;
    final lu = jourRelatif(c.lecture.luLe, maintenant);
    final edit = c.edit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Encart(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                c.estUneSuite
                    ? 'Une suite est parue · lu $lu'
                    : 'Lu $lu à ${heure(c.lecture.luLe)}',
                style: typo.note,
              ),
              const SizedBox(height: 4),
              Text(
                a.mark.isEmpty ? a.title : '${a.mark} ${a.title}',
                style: typo.titreCarte.copyWith(fontSize: 22),
              ),
              const SizedBox(height: 8),
              if (edit != null)
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${edit.entete} : ',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      TextSpan(text: edit.texte),
                    ],
                  ),
                  style: typo.resume.copyWith(fontSize: 16.5),
                )
              else ...[
                Text(a.excerpt, style: typo.resume.copyWith(fontSize: 16.5)),
                const SizedBox(height: 6),
                Text('La suite de : ${c.lecture.titre}', style: typo.note),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: FilledButton(
                onPressed: () => openArticle(context, [a], a),
                child: Text(
                  c.estUneSuite ? 'Lire la suite' : 'Relire l’article',
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: OutlinedButton(
                onPressed: () => context.read<Memoire>().noter(c),
                child: const Text('C’est noté'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
