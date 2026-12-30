import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../state/memoire.dart';
import '../state/reglages.dart';
import '../theme.dart';
import '../widgets/barre_ecoute.dart';
import '../widgets/choix_avis.dart';
import '../widgets/choix_compteur.dart';
import '../widgets/choix_nuit.dart';
import '../widgets/ecran.dart';
import '../widgets/journal_bits.dart';
import '../widgets/notification_polie.dart';
import 'a_faire_view.dart';
import 'accueil_screen.dart';
import 'page_screen.dart';
import 'secours_view.dart';

/// Tous les réglages, dans l'ordre où l'on en a besoin.
class ReglagesScreen extends StatelessWidget {
  const ReglagesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final r = context.watch<Reglages>();
    void page(String titre, List<Widget> enfants) => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Ecran(titre: titre, enfants: enfants),
      ),
    );

    return Ecran(
      titre: 'Réglages',
      aGauche: 6,
      enfants: [
        LigneInterrupteur(
          titre: 'Grand confort visuel',
          texte: 'Grands caractères, gros boutons, l’écoute en premier.',
          valeur: r.grandConfort,
          onChanged: r.setGrandConfort,
        ),
        const Etiquette(label: 'L’édition de nuit'),
        const ChoixNuit(),
        const Etiquette(label: 'Le journal à emporter'),
        Text(
          'Télécharger l’édition du jour, images comprises, pour la lire sans '
          'réseau.',
          style: context.typo.note,
        ),
        ChoixUnique(
          valeurs: Emporter.values,
          choisie: r.emporter,
          libelle: (v) => v.libelle,
          onChoix: r.setEmporter,
        ),
        const Etiquette(label: 'Et aussi'),
        LigneLien(
          titre: 'Notifications',
          texte: r.avis(Avis.publications)
              ? 'Une à chaque nouvel article'
              : r.auMoinsUnAvis
              ? 'Une par jour au maximum, hors urgence'
              : 'Toutes éteintes',
          onTap: () => page('Notifications', const [
            TitrePage('Les notifications de votre choix'),
            ChoixAvis(),
          ]),
        ),
        LigneLien(
          titre: 'La notification polie',
          texte: 'Les widgets de l’écran d’accueil',
          onTap: () => page('Widgets', const [NotificationPolie()]),
        ),
        LigneLien(
          titre: 'Mes appareils',
          texte: r.appareils.isEmpty
              ? 'Aucun pour l’instant'
              : r.appareils.length == 1
              ? '1 coché'
              : '${r.appareils.length} cochés',
          onTap: () => page('Mes appareils', const [
            TitrePage('Qu’avez-vous à la maison ?'),
            MesAppareils(ouvert: true),
          ]),
        ),
        LigneLien(
          titre: 'Le proche à appeler',
          texte: r.procheNom.isEmpty ? 'À remplir' : r.procheNom,
          onTap: () => remplirProche(context),
        ),
        LigneLien(
          titre: 'La voix de l’appareil',
          texte: r.voixSecours
              ? 'Quand celle du journal n’a pas encore lu un article'
              : 'Seulement quand vous la demandez',
          onTap: () => montrerVoix(context),
        ),
        LigneLien(
          titre: 'Ce que le journal compte',
          texte: r.compter
              ? 'Des totaux, jamais qui lit'
              : 'Coupé sur cet appareil',
          onTap: () => page('Le compteur', const [DetailCompteur()]),
        ),
        LigneLien(
          titre: 'Vie privée',
          texte: 'Ce que deviennent vos données, et vos droits',
          onTap: () {
            final (slug, titre) = AppConfig.pageViePrivee;
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => PageScreen(slug: slug, title: titre),
              ),
            );
          },
        ),
        LigneLien(
          titre: 'Oublier mes lectures',
          texte: 'Efface la liste des articles ouverts sur cet appareil',
          onTap: () => _oublier(context),
        ),
        LigneLien(
          titre: 'Revoir la présentation de l’app',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (context) =>
                  AccueilScreen(onFini: () => Navigator.of(context).pop()),
            ),
          ),
        ),
        LigneLien(
          titre: 'Licences et crédits',
          onTap: () => showLicensePage(
            context: context,
            applicationName: AppConfig.appName,
            applicationLegalese:
                'Julie, la voix du journal : Qwen3-TTS (Apache 2.0). '
                'Avant elle, Estelle : Kyutai Pocket TTS (CC BY 4.0).',
          ),
        ),
      ],
    );
  }

  Future<void> _oublier(BuildContext context) async {
    final memoire = context.read<Memoire>();
    final oui = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Oublier mes lectures ?', style: context.typo.titreUne),
        content: Text(
          'L’app ne saura plus quels articles vous avez ouverts, et ne pourra '
          'plus vous dire lesquels ont changé. Vos favoris et votre rang '
          'restent.',
          style: context.typo.resume,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Oublier'),
          ),
        ],
      ),
    );
    if (oui ?? false) memoire.oublier();
  }
}
