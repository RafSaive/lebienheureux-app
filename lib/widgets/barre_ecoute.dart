import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../ecoute/ecoute_controller.dart';
import '../ecoute/moteur_telephone.dart';
import '../state/reglages.dart';
import '../theme.dart';
import '../util/dates.dart';
import 'ecran.dart';
import 'journal_bits.dart';
import 'mise_en_page.dart';
import 'touche.dart';

/// L'écoute en cours, en bas de l'écran. Rien quand personne n'écoute.
class BarreEcoute extends StatelessWidget {
  const BarreEcoute({
    super.key,
    this.seule = false,
    this.messagesSeuls = false,
  });

  /// Seule en bas de l'écran : elle laisse la place du geste d'accueil.
  final bool seule;

  /// Sur l'onglet Écouter, les commandes sont déjà en grand dans la page.
  final bool messagesSeuls;

  @override
  Widget build(BuildContext context) {
    final ecoute = context.watch<EcouteController>();
    final e = context.encres;
    final proposition = ecoute.proposition;
    final message = proposition ?? ecoute.erreur;
    if (message != null) {
      return _Fond(
        seule: seule,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(width: 16),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(message, style: context.typo.note),
                    if (proposition != null)
                      TextButton(
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          foregroundColor: e.rouge,
                        ),
                        onPressed: ecoute.avecLeTelephone,
                        child: const Text('Écouter la voix de l’appareil'),
                      ),
                    if (ecoute.peutReessayer)
                      TextButton(
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          foregroundColor: e.rouge,
                        ),
                        onPressed: ecoute.reessayer,
                        child: const Text('Réessayer'),
                      ),
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: 'Fermer',
              icon: const Icon(Icons.close_rounded),
              onPressed: ecoute.effacerErreur,
            ),
          ],
        ),
      );
    }
    final article = ecoute.article;
    if (messagesSeuls || !ecoute.active || article == null) {
      return const SizedBox.shrink();
    }
    return _Fond(
      seule: seule,
      child: Row(
        children: [
          BoutonLecture(taille: 26, couleur: e.rouge, fin: true),
          Expanded(
            child: MergeSemantics(
              child: Semantics(
                button: true,
                label: 'Réglages de l’écoute',
                child: InkWell(
                  onTap: () => montrerEcoute(context),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      heightFactor: 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            article.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.typo.titreCarte.copyWith(
                              fontSize: 15.5,
                              height: 1.2,
                            ),
                          ),
                          Text(
                            _etat(ecoute),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.typo.credit.copyWith(
                              fontSize: 11.5,
                              height: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (ecoute.rang + 1 < ecoute.file.length)
            IconButton(
              tooltip: 'Article suivant',
              style: _fin,
              icon: const Icon(Icons.skip_next_rounded, size: 26),
              onPressed: ecoute.suivant,
            ),
          IconButton(
            tooltip: 'Arrêter l’écoute',
            style: _fin,
            icon: const Icon(Icons.close_rounded, size: 21),
            onPressed: ecoute.arreter,
          ),
        ],
      ),
    );
  }

  static String _etat(EcouteController c) {
    if (c.prepare) return 'La voix se prépare…';
    final place = c.file.length > 1
        ? 'Article ${c.rang + 1} sur ${c.file.length}'
        : 'À l’écoute';
    if (c.enLecture && c.absents > 0) {
      return '$place, ${c.absents} sans Julie pour l’instant';
    }
    if (!c.enLecture) return '$place, en pause';
    if (c.voixDuJournal) return place;
    return c.file.length > 1
        ? '$place, voix de l’appareil'
        : 'Voix de l’appareil, en attendant Julie';
  }
}

/// Une ligne fine, que le doigt touche encore sans viser.
final _fin = IconButton.styleFrom(
  fixedSize: const Size(48, 44),
  padding: EdgeInsets.zero,
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
);

class _Fond extends StatelessWidget {
  const _Fond({required this.child, required this.seule});

  final Widget child;
  final bool seule;

  @override
  Widget build(BuildContext context) => Material(
    color: context.encres.papierCreux,
    child: Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.encres.filet)),
      ),
      child: SafeArea(
        top: false,
        bottom: false,
        minimum: EdgeInsets.only(bottom: seule ? blancDuBas(context) : 0),
        child: child,
      ),
    ),
  );
}

/// Lecture, pause ou préparation, selon l'état.
class BoutonLecture extends StatelessWidget {
  const BoutonLecture({
    super.key,
    this.taille = 30,
    this.couleur,
    this.fin = false,
  });

  final double taille;
  final Color? couleur;

  /// Dans la ligne du bas de l'écran.
  final bool fin;

  @override
  Widget build(BuildContext context) {
    final ecoute = context.watch<EcouteController>();
    if (ecoute.prepare) {
      return SizedBox.square(
        dimension: taille + 18,
        child: Center(
          child: SizedBox.square(
            dimension: taille * 0.66,
            child: const CircularProgressIndicator(strokeWidth: 2.4),
          ),
        ),
      );
    }
    return IconButton(
      tooltip: ecoute.enLecture ? 'Pause' : 'Reprendre',
      style: fin ? _fin : null,
      iconSize: taille,
      color: couleur,
      icon: Icon(
        ecoute.enLecture ? Icons.pause_rounded : Icons.play_arrow_rounded,
      ),
      onPressed: ecoute.enLecture ? ecoute.pause : ecoute.reprendre,
    );
  }
}

void montrerEcoute(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => const _FeuilleEcoute(),
);

/// Tous les réglages de l'écoute : ce qui passe, la vitesse, l'arrêt.
class _FeuilleEcoute extends StatelessWidget {
  const _FeuilleEcoute();

  @override
  Widget build(BuildContext context) {
    final ecoute = context.watch<EcouteController>();
    final article = ecoute.article;
    final typo = context.typo;
    if (!ecoute.active || article == null) {
      return Padding(
        padding: const EdgeInsets.all(28),
        child: Text(
          'L’écoute est terminée. Bonne fin de pause !',
          textAlign: TextAlign.center,
          style: typo.chapo,
        ),
      );
    }
    final vitesse = ecoute.vitesse;
    final arret = ecoute.arretPrevu;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              ecoute.file.length > 1
                  ? 'ARTICLE ${ecoute.rang + 1} SUR ${ecoute.file.length}'
                  : 'À L’ÉCOUTE',
              style: typo.signe,
            ),
            const SizedBox(height: 4),
            Text(article.title, style: typo.titreUne),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  tooltip: 'Article précédent',
                  iconSize: 40,
                  icon: const Icon(Icons.skip_previous_rounded),
                  onPressed: ecoute.precedent,
                ),
                const SizedBox(width: 14),
                BoutonLecture(taille: 64, couleur: context.encres.rouge),
                const SizedBox(width: 14),
                IconButton(
                  tooltip: 'Article suivant',
                  iconSize: 40,
                  icon: const Icon(Icons.skip_next_rounded),
                  onPressed: ecoute.suivant,
                ),
              ],
            ),
            const Etiquette(label: 'Vitesse'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final v in EcouteController.vitesses)
                  Pastille(
                    label: '× ${'$v'.replaceAll('.', ',')}',
                    choisie: vitesse == v,
                    onTap: () => ecoute.setVitesse(v),
                  ),
              ],
            ),
            const Etiquette(label: 'Arrêter'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Pastille(
                  label: 'À la fin de l’article',
                  choisie: ecoute.arretFinArticle,
                  onTap: () => ecoute.programmerArret(
                    finArticle: !ecoute.arretFinArticle,
                  ),
                ),
                for (final minutes in const [10, 20, 30])
                  Pastille(
                    label: 'Dans $minutes min',
                    choisie: false,
                    onTap: () => ecoute.programmerArret(
                      duree: Duration(minutes: minutes),
                    ),
                  ),
              ],
            ),
            if (arret != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'La voix se taira à ${heure(arret)}.',
                        style: typo.note,
                      ),
                    ),
                    TextButton(
                      onPressed: ecoute.programmerArret,
                      child: const Text('Annuler'),
                    ),
                  ],
                ),
              ),
            const Etiquette(label: 'La voix'),
            Text(switch (ecoute.voix) {
              final voix? =>
                '${voix.nom} lit cet article pour le journal. Une voix de '
                    'synthèse ${voix.credit}.',
              null =>
                '${ecoute.moteur.nom}. C’est la voix de votre appareil : '
                    'Julie, celle du journal, n’a pas encore lu cet article.',
            }, style: typo.note),
            const SizedBox(height: 8),
            LigneLien(
              titre: 'Choisir la voix de l’appareil',
              onTap: () => montrerVoix(context),
            ),
          ],
        ),
      ),
    );
  }
}

void montrerVoix(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => const _FeuilleVoix(),
);

/// Les voix françaises du téléphone, la meilleure d'abord.
class _FeuilleVoix extends StatefulWidget {
  const _FeuilleVoix();

  @override
  State<_FeuilleVoix> createState() => _FeuilleVoixState();
}

class _FeuilleVoixState extends State<_FeuilleVoix> {
  final _voix = MoteurTelephone.voixDisponibles();

  @override
  Widget build(BuildContext context) {
    final reglages = context.watch<Reglages>();
    final ios = Theme.of(context).platform == TargetPlatform.iOS;
    return SafeArea(
      child: FutureBuilder(
        future: _voix,
        builder: (context, snap) {
          final voix = snap.data ?? const <VoixTelephone>[];
          final choisie = reglages.voix ?? voix.firstOrNull?.id;
          return ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
            children: [
              TitrePage(
                'La voix de l’appareil',
                note:
                    'Julie, la voix du journal, passe toujours en premier. '
                    'Celle de l’appareil dépanne quand un article n’est pas '
                    'encore lu, ou quand le réseau manque.',
              ),
              LigneInterrupteur(
                titre: 'Dépanner sans demander',
                texte: 'Sinon, l’app vous le propose à chaque fois.',
                valeur: reglages.voixSecours,
                onChanged: reglages.setVoixSecours,
              ),
              for (final v in voix)
                Touche(
                  choisie: v.id == choisie,
                  onTap: () => reglages.setVoix(v.id),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: [
                        Icon(
                          v.id == choisie
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          color: context.encres.rouge,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(v.libelle, style: context.typo.bouton),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                ios
                    ? 'Une voix bien plus naturelle se télécharge gratuitement '
                          'dans les Réglages : cherchez « Voix » dans la partie '
                          'Accessibilité, puis prenez en français une voix '
                          '« Premium » ou « Améliorée ».'
                    : 'Une voix plus naturelle s’installe gratuitement dans '
                          'les Paramètres : cherchez « Synthèse vocale », puis '
                          'les données vocales françaises.',
                style: context.typo.note,
              ),
            ],
          );
        },
      ),
    );
  }
}
