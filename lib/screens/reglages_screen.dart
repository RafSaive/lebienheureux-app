import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../state/memoire.dart';
import '../state/reglages.dart';
import '../theme.dart';
import '../widgets/barre_ecoute.dart';
import '../widgets/choix_avis.dart';
import '../widgets/choix_compteur.dart';
import '../widgets/ecran.dart';
import '../widgets/journal_bits.dart';
import '../widgets/notification_polie.dart';
import 'a_faire_view.dart';
import 'accueil_screen.dart';
import 'secours_view.dart';

/// Tous les réglages, dans l'ordre où l'on en a besoin.
class ReglagesScreen extends StatelessWidget {
  const ReglagesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final r = context.watch<Reglages>();
    void page(String titre, Widget contenu) => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Ecran(titre: titre, enfants: [contenu]),
      ),
    );

    return Ecran(
      titre: 'Réglages',
      enfants: [
        LigneInterrupteur(
          titre: 'Grand confort',
          texte: 'Grands caractères, gros boutons, l’écoute en premier.',
          valeur: r.grandConfort,
          onChanged: r.setGrandConfort,
        ),
        const Etiquette(label: 'L’édition de nuit'),
        _Choix(
          valeurs: EditionDeNuit.values,
          choisie: r.nuit,
          libelle: (v) => v.libelle,
          onChoix: r.setNuit,
        ),
        const Etiquette(label: 'Le journal à emporter'),
        Text(
          'Télécharger l’édition du jour, images comprises, pour la lire sans '
          'réseau.',
          style: context.typo.note,
        ),
        _Choix(
          valeurs: Emporter.values,
          choisie: r.emporter,
          libelle: (v) => v.libelle,
          onChoix: r.setEmporter,
        ),
        const Etiquette(label: 'Et aussi'),
        LigneLien(
          titre: 'Notifications',
          texte: r.auMoinsUnAvis
              ? 'Une par jour au maximum, hors urgence'
              : 'Toutes éteintes',
          onTap: () => page(
            'Notifications',
            const Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [TitrePage('Des notifications rares'), ChoixAvis()],
            ),
          ),
        ),
        LigneLien(
          titre: 'La notification polie',
          texte: 'Les widgets de l’écran d’accueil',
          onTap: () => page('Widgets', const NotificationPolie()),
        ),
        LigneLien(
          titre: 'Mes appareils',
          texte: r.appareils.isEmpty
              ? 'Aucun pour l’instant'
              : '${r.appareils.length} cochés',
          onTap: () => page('Mes appareils', const MesAppareils(ouvert: true)),
        ),
        LigneLien(
          titre: 'Le proche à appeler',
          texte: r.procheNom.isEmpty ? 'À remplir' : r.procheNom,
          onTap: () => remplirProche(context),
        ),
        LigneLien(
          titre: 'La voix du téléphone',
          texte: r.voixSecours
              ? 'Quand Estelle n’a pas encore lu un article'
              : 'Seulement quand vous la demandez',
          onTap: () => montrerVoix(context),
        ),
        LigneLien(
          titre: 'Ce que le journal compte',
          texte: r.compter
              ? 'Des totaux, jamais qui lit'
              : 'Coupé sur ce téléphone',
          onTap: () => page('Le compteur', const DetailCompteur()),
        ),
        LigneLien(
          titre: 'Oublier mes lectures',
          texte: 'Efface la liste des articles ouverts sur ce téléphone',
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
                'La voix du journal : Estelle, Kyutai Pocket TTS (CC BY 4.0).',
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

class _Choix<T> extends StatelessWidget {
  const _Choix({
    required this.valeurs,
    required this.choisie,
    required this.libelle,
    required this.onChoix,
  });

  final List<T> valeurs;
  final T choisie;
  final String Function(T) libelle;
  final ValueChanged<T> onChoix;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final v in valeurs)
        Semantics(
          inMutuallyExclusiveGroup: true,
          checked: v == choisie,
          child: InkWell(
            onTap: () => onChoix(v),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Row(
                children: [
                  Icon(
                    v == choisie
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: v == choisie
                        ? context.encres.rouge
                        : context.encres.encrePale,
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(libelle(v), style: context.typo.resume)),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}
