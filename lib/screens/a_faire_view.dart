import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../avis/avertisseur.dart';
import '../models/appareils.dart';
import '../models/echeance.dart';
import '../services/liens.dart';
import '../state/a_faire_controller.dart';
import '../state/horloge.dart';
import '../state/reglages.dart';
import '../theme.dart';
import '../util/dates.dart';
import '../widgets/ecran.dart';
import '../widgets/mise_en_page.dart';
import '../widgets/journal_bits.dart';
import '../widgets/touche.dart';

/// L'onglet « À faire » : les dates à ne pas rater, puis ce qui touche les
/// appareils du lecteur.
class AFaireView extends StatelessWidget {
  const AFaireView({super.key});

  @override
  Widget build(BuildContext context) {
    final controleur = context.watch<AFaireController>();
    final echeances = controleur.echeances;

    return RefreshIndicator(
      onRefresh: () => controleur.rafraichir(force: true),
      child: DoublePage(
        nom: 'a-faire',
        enTete: true,
        debut: [
          const TitrePage(
            'À faire avant le…',
            note:
                'Les dates annoncées dans nos articles. Le rappel est programmé '
                'par votre appareil, trois jours avant.',
          ),
          if (echeances.isEmpty)
            Text(
              'Rien d’urgent pour l’instant. Profitez-en.',
              style: context.typo.resume,
            ),
          for (final e in echeances) ...[
            const Filet(margin: 0),
            _LigneEcheance(e),
          ],
        ],
        suite: [
          if (deuxPages(context) == null) const SizedBox(height: 30),
          const TitrePage('Ça me concerne'),
          const MesAppareils(),
          const SizedBox(height: 8),
          ..._concernes(context, controleur),
        ],
      ),
    );
  }

  List<Widget> _concernes(BuildContext context, AFaireController c) {
    if (context.watch<Reglages>().appareils.isEmpty) return const [];
    final concernes = c.concernes;
    final depuis = c.incompletDepuis;
    final jour = depuis == null ? null : jourMois(depuis.toLocal());
    return [
      if (concernes.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            !c.charge
                ? 'Le capybara relit les derniers articles…'
                : !c.aUnIndex
                ? 'Les articles n’arrivent pas : impossible de dire ce qui '
                      'vous concerne. Tirez la page vers le bas pour réessayer.'
                : jour == null
                ? 'Aucun article des deux derniers mois ne vous demande un '
                      'geste.'
                : 'Aucun article paru depuis le $jour ne vous demande un '
                      'geste.',
            style: context.typo.resume,
          ),
        ),
      for (final x in concernes) ...[const Filet(margin: 0), _LigneConcerne(x)],
      const Filet(margin: 0),
      const SizedBox(height: 14),
      if (jour != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'La connexion a coupé en route : les articles d’avant le $jour '
            'n’ont pas été relus. Tirez la page vers le bas pour réessayer.',
            style: context.typo.note,
          ),
        ),
      Text(
        'Une absence d’alerte ne veut pas dire que tout va bien : le journal '
        'ne voit pas tout. Gardez les mises à jour automatiques.',
        style: context.typo.note,
      ),
    ];
  }
}

/// Une date sur sa feuille d'éphéméride, le geste, le rappel.
class _LigneEcheance extends StatelessWidget {
  const _LigneEcheance(this.echeance);

  final Echeance echeance;

  @override
  Widget build(BuildContext context) {
    final c = context.watch<AFaireController>();
    final e = context.encres;
    final typo = context.typo;
    final cle = AFaireController.cleEcheance(echeance);
    final fait = c.estFait(cle);
    final maintenant = context.watch<Horloge>().maintenant;
    final jours = echeance.joursRestants(maintenant);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (fait)
            CaseAFaire(
              fait: true,
              label: 'Fait : ${echeance.titre}',
              onChanged: () => c.basculerFait(cle),
            )
          else
            Ephemeride(echeance),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Touche(
                  onTap: () => _ouvrir(context),
                  child: Text(
                    echeance.titre,
                    style: fait
                        ? typo.titreCarte.copyWith(
                            color: e.encrePale,
                            decoration: TextDecoration.lineThrough,
                          )
                        : typo.titreCarte,
                  ),
                ),
                if (!fait) ...[
                  if (echeance.precision == Precision.jour && jours <= 7) ...[
                    const SizedBox(height: 4),
                    Text(
                      switch (jours) {
                        <= 0 => 'C’est aujourd’hui',
                        1 => 'C’est demain',
                        _ => 'Encore $jours jours',
                      },
                      style: typo.signe.copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (echeance.geste.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(echeance.geste, style: typo.resume),
                  ],
                  Wrap(
                    spacing: 4,
                    children: [
                      _BoutonRappel(echeance),
                      TextButton.icon(
                        style: _discret(e),
                        onPressed: () => c.basculerFait(cle),
                        icon: const Icon(Icons.check_rounded, size: 20),
                        label: const Text('C’est fait'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _ouvrir(BuildContext context) {
    if (echeance.articleId case final id?) {
      ouvrirArticleParId(context, id);
    } else if (echeance.lien.isNotEmpty) {
      ouvrirLien(context, echeance.lien);
    }
  }
}

ButtonStyle _discret(Encres e) => TextButton.styleFrom(
  foregroundColor: e.encreDoux,
  padding: const EdgeInsets.only(right: 10),
  textStyle: const TextStyle(
    fontFamily: Fonts.sans,
    fontSize: 14,
    fontWeight: FontWeight.w600,
  ),
);

class _BoutonRappel extends StatelessWidget {
  const _BoutonRappel(this.echeance);

  final Echeance echeance;

  @override
  Widget build(BuildContext context) {
    final c = context.watch<AFaireController>();
    final maintenant = context.watch<Horloge>().maintenant;
    final quand = echeance.rappel(maintenant);
    if (quand == null) return const SizedBox.shrink();
    final actif =
        c.aRappel(echeance) && context.watch<Reglages>().avis(Avis.echeances);
    return TextButton.icon(
      style: _discret(context.encres).copyWith(
        foregroundColor: actif
            ? WidgetStatePropertyAll(context.encres.rouge)
            : null,
      ),
      onPressed: () => _basculer(context, actif),
      icon: Icon(
        actif ? Icons.notifications_active : Icons.notifications_none,
        size: 20,
      ),
      label: Text(actif ? 'Rappel le ${jourMois(quand)}' : 'Me le rappeler'),
    );
  }

  /// Demander un rappel, c'est accepter les notifications d'échéance : on
  /// allume l'interrupteur correspondant, et rien d'autre.
  Future<void> _basculer(BuildContext context, bool actif) async {
    final c = context.read<AFaireController>();
    final reglages = context.read<Reglages>();
    final messager = ScaffoldMessenger.of(context);
    if (!actif && !reglages.avis(Avis.echeances)) {
      final obstacle = await context.read<Avertisseur>().obstacle();
      if (obstacle != null) {
        messager.showSnackBar(SnackBar(content: Text(obstacle)));
        return;
      }
      await reglages.setAvis(Avis.echeances, true);
    }
    if (c.aRappel(echeance) == actif) c.basculerRappel(echeance);
  }
}

/// Une page d'éphéméride : le mois en rouge, le jour dessous.
class Ephemeride extends StatelessWidget {
  const Ephemeride(this.echeance, {super.key});

  final Echeance echeance;

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    final typo = context.typo;
    final exact = echeance.precision == Precision.jour;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: Builder(
        builder: (context) => Semantics(
          label: echeance.enClair,
          excludeSemantics: true,
          child: Container(
            width: MediaQuery.textScalerOf(context).scale(66),
            decoration: BoxDecoration(
              border: Border.all(color: e.rouge, width: 1.3),
              borderRadius: BorderRadius.circular(9),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  color: e.rouge,
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text(
                    echeance.mois,
                    textAlign: TextAlign.center,
                    style: typo.signe.copyWith(
                      color: e.papier,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 5, 4, 7),
                  child: Text(
                    echeance.jour,
                    textAlign: TextAlign.center,
                    style: typo.titreCarte.copyWith(
                      fontSize: exact ? 24 : 15,
                      height: 1.1,
                      color: e.rouge,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Les appareils cochés ; toute la liste se déplie pour les changer.
class MesAppareils extends StatefulWidget {
  const MesAppareils({super.key, this.ouvert = false});

  final bool ouvert;

  @override
  State<MesAppareils> createState() => _MesAppareilsState();
}

class _MesAppareilsState extends State<MesAppareils> {
  late bool _ouvert =
      widget.ouvert || context.read<Reglages>().appareils.isEmpty;

  @override
  Widget build(BuildContext context) {
    final reglages = context.watch<Reglages>();
    final choix = reglages.appareils;

    Widget pastilles(Iterable<Appareil> liste) => Wrap(
      spacing: 8,
      runSpacing: 10,
      children: [
        for (final a in liste)
          Pastille(
            label: a.nom,
            choisie: choix.contains(a.id),
            onTap: () => reglages.basculerAppareil(a.id),
          ),
      ],
    );

    if (!_ouvert) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          pastilles(appareils.where((a) => choix.contains(a.id))),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () => setState(() => _ouvert = true),
              child: const Text('Changer la liste ›'),
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Cochez ce que vous avez à la maison. La liste reste sur cet '
          'appareil.',
          style: context.typo.note,
        ),
        for (final famille in {for (final a in appareils) a.famille}) ...[
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 8),
            child: Text(famille, style: context.typo.signe),
          ),
          pastilles(appareils.where((a) => a.famille == famille)),
        ],
        if (!widget.ouvert && choix.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () => setState(() => _ouvert = false),
              child: const Text('C’est tout ›'),
            ),
          ),
      ],
    );
  }
}

class _LigneConcerne extends StatelessWidget {
  const _LigneConcerne(this.concerne);

  final Concerne concerne;

  @override
  Widget build(BuildContext context) {
    final c = context.watch<AFaireController>();
    final a = concerne.article;
    final cle = AFaireController.cleArticle(a.id);
    final fait = c.estFait(cle);
    final typo = context.typo;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CaseAFaire(
            fait: fait,
            label: 'Fait : ${a.title}',
            onChanged: () => c.basculerFait(cle),
          ),
          Expanded(
            child: Touche(
              onTap: () => ouvrirArticleParId(context, a.id),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    [
                      for (final x in concerne.appareils) x.nom.toUpperCase(),
                      if (fait) 'FAIT' else signeDate(a.date),
                    ].join(' · '),
                    style: typo.signe,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    a.mark.isEmpty ? a.title : '${a.mark} ${a.title}',
                    style: fait
                        ? typo.titreCarte.copyWith(
                            color: context.encres.encrePale,
                          )
                        : typo.titreCarte,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
