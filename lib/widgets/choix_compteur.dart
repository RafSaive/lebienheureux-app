import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/reglages.dart';
import '../theme.dart';
import 'ecran.dart';
import 'journal_bits.dart';
import 'mise_en_page.dart';

/// L'interrupteur du compteur, le même à l'accueil et dans les réglages.
class ChoixCompteur extends StatelessWidget {
  const ChoixCompteur({super.key});

  @override
  Widget build(BuildContext context) {
    final r = context.watch<Reglages>();
    return LigneInterrupteur(
      titre: 'Compter les lectures, sans savoir qui lit',
      texte:
          'Des totaux, sans nom ni identifiant. Ils aident la rédaction à '
          'savoir ce qui vous sert.',
      valeur: r.compter,
      onChanged: r.setCompter,
    );
  }
}

/// Tout ce que l'app compte, et tout ce qu'elle ne compte pas.
class DetailCompteur extends StatelessWidget {
  const DetailCompteur({super.key});

  static const _compte = [
    'L’ouverture de l’app, et si c’est la première de la semaine ou du mois',
    'Les articles ouverts, le temps passé dessus, et s’ils sont lus jusqu’au '
        'bout',
    'Les écoutes : quelle voix, combien de temps, et si l’on va à la fin',
    'Les écrans visités, le temps passé dans l’app et jusqu’où l’on déroule '
        'le journal',
    'La durée de pause choisie, les pauses finies, les partages, et si une '
        'recherche a trouvé quelque chose',
    'Si l’on arrive par un widget, une notification, un lien ou le menu '
        'Partager',
    'Le système de l’appareil, la version de l’app, le grand confort et les '
        'notifications allumés ou non, et l’ancienneté de l’app sur cet '
        'appareil, par tranches',
  ];

  static const _jamais = [
    'Votre nom, votre numéro, ou un identifiant d’appareil',
    'Vos appareils, vos dossiers suivis, vos favoris, et les mots que vous '
        'cherchez',
    'Le proche à appeler et les fiches de secours que vous ouvrez',
    'Ce que vous donnez au Labo : liens, QR codes et photos',
  ];

  @override
  Widget build(BuildContext context) {
    final typo = context.typo;
    Widget liste(List<String> lignes, IconData icone, Color couleur) => Column(
      children: [
        for (final l in lignes)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(icone, size: 20, color: couleur),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(l, style: typo.resume)),
              ],
            ),
          ),
      ],
    );

    return EnDeux(
      debut: [
        const TitrePage(
          'Combien, jamais qui',
          note:
              'Le journal compte ses lecteurs comme un kiosque compte ses '
              'exemplaires.',
        ),
        const ChoixCompteur(),
        const Etiquette(label: 'Ce qui est compté'),
        liste(_compte, Icons.add, context.encres.encre),
      ],
      suite: [
        const Etiquette(label: 'Ce qui ne l’est jamais'),
        liste(_jamais, Icons.close, context.encres.rouge),
        const Etiquette(label: 'Où vont ces totaux'),
        Text(
          'Dans Umami, l’outil de mesure du site, installé sur un serveur de '
          'la rédaction. Ils ne sont ni vendus ni croisés avec autre chose.',
          style: typo.resume,
        ),
        const SizedBox(height: 10),
        Text(
          'Sans identifiant, nous ne savons pas qui vous êtes. Comme pour '
          'n’importe quel site, votre adresse de connexion passe '
          'par ce serveur. Umami en déduit un pays et une ville approximative, '
          'puis ne la garde pas.',
          style: typo.note,
        ),
        const SizedBox(height: 10),
        Text(
          'Quand vous cherchez, vos mots partent au site, qui doit bien les '
          'lire pour vous répondre. Ils n’entrent pas dans ces totaux.',
          style: typo.note,
        ),
      ],
    );
  }
}
