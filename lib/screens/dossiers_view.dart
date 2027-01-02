import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/dossiers_controller.dart';
import '../state/horloge.dart';
import '../state/journal_controller.dart';
import '../theme.dart';
import '../util/dates.dart';
import '../widgets/dossier_carte.dart';
import '../widgets/ecran.dart';
import '../widgets/journal_bits.dart';
import '../widgets/mise_en_page.dart';
import 'dossier_screen.dart';
import 'numeros_screen.dart';

/// L'onglet « Dossiers » : les affaires qui durent, puis les anciens numéros.
class DossiersView extends StatelessWidget {
  const DossiersView({super.key});

  @override
  Widget build(BuildContext context) {
    final controleur = context.watch<DossiersController>();
    final dossiers = controleur.dossiers;
    final suivis = dossiers.where((d) => d.suivi).toList();
    final autres = dossiers.where((d) => !d.suivi).toList();

    return RefreshIndicator(
      onRefresh: context.read<JournalController>().refresh,
      child: DoublePage(
        nom: 'dossiers',
        enTete: true,
        debut: [
          const TitrePage(
            'Les dossiers',
            note:
                'Les affaires qui durent, avec un état des lieux tenu à jour. '
                'Suivre un dossier le fait remonter dans votre pause.',
          ),
          if (dossiers.isEmpty)
            Text(
              'Les dossiers arrivent dès que la connexion revient.',
              style: context.typo.resume,
            ),
          if (suivis.isNotEmpty) ...[
            const Etiquette(label: 'Vous suivez'),
            for (final d in suivis) _CarteDossier(d),
          ],
          if (autres.isNotEmpty) ...[
            Etiquette(
              label: suivis.isEmpty ? 'Tous les dossiers' : 'Les autres',
            ),
            for (final d in autres) _CarteDossier(d),
          ],
        ],
        suite: const [
          Etiquette(label: 'Les anciens numéros'),
          _AnciensNumeros(),
        ],
      ),
    );
  }
}

class _CarteDossier extends StatelessWidget {
  const _CarteDossier(this.dossier);

  final Dossier dossier;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: CarteDossier(
        dossier: dossier,
        noteNouveautes: resumeNouveautes(dossier),
        onTap: () => ouvrirDossier(context, dossier.id),
        action: BoutonSuivre(dossier: dossier),
      ),
    );
  }
}

/// « 2 nouveaux épisodes depuis votre visite », ou null s'il n'y a rien.
String? resumeNouveautes(Dossier d) {
  final n = d.nouveauxEpisodes;
  if (n > 0) {
    return n == 1
        ? 'Un nouvel épisode depuis votre visite'
        : '$n nouveaux épisodes depuis votre visite';
  }
  return d.nouveautes > 0 ? 'L’état des lieux a changé' : null;
}

/// « Suivre » / « Suivi », avec une étoile du journal.
class BoutonSuivre extends StatelessWidget {
  const BoutonSuivre({super.key, required this.dossier});

  final Dossier dossier;

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    final suivi = dossier.suivi;
    return MergeSemantics(
      child: Semantics(
        toggled: suivi,
        child: TextButton.icon(
          style: TextButton.styleFrom(
            foregroundColor: suivi ? e.rouge : e.encreDoux,
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
          onPressed: () => context.read<DossiersController>().basculer(dossier),
          icon: Icon(suivi ? Icons.star_rounded : Icons.star_border_rounded),
          label: Text(
            suivi ? 'Suivi' : 'Suivre',
            semanticsLabel: 'Suivre ${dossier.nom}',
          ),
        ),
      ),
    );
  }
}

class _AnciensNumeros extends StatelessWidget {
  const _AnciensNumeros();

  @override
  Widget build(BuildContext context) {
    final aujourdhui = DateUtilsJour.jour(context.watch<Horloge>().maintenant);
    DateTime avant({int jours = 0, int mois = 0, int annees = 0}) => DateTime(
      aujourdhui.year - annees,
      aujourdhui.month - mois,
      aujourdhui.day - jours,
    );
    final reperes = [
      ('Hier', avant(jours: 1)),
      ('Il y a un mois', avant(mois: 1)),
      ('Il y a un an', avant(annees: 1)),
    ].where((r) => !r.$2.isBefore(premierJour));
    return Column(
      children: [
        for (final (titre, jour) in reperes)
          LigneLien(
            titre: titre,
            texte:
                'Le journal du ${jourMois(jour)}, numéro '
                '${chiffresRomains(numeroDuJour(jour))}',
            onTap: () => ouvrirNumero(context, jour),
          ),
        LigneLien(
          titre: 'Toute la collection',
          texte: 'Un numéro par jour depuis le 26 août 2026',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const CollectionScreen()),
          ),
        ),
      ],
    );
  }
}
