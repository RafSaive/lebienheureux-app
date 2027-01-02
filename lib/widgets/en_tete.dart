import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../state/feed_controller.dart';
import '../state/horloge.dart';
import '../state/retour_au_journal.dart';
import '../theme.dart';
import '../util/dates.dart';
import 'manchette.dart';
import 'mise_en_page.dart';
import 'touche.dart';

/// L'en-tête de la couverture, en haut de chaque page du journal : la
/// manchette, la date et le numéro. Il monte avec la page quand on lit, et le
/// toucher ramène à la une.
class EnTete extends StatelessWidget {
  const EnTete({super.key, this.jour, this.bas = 12});

  /// Le jour d'un ancien numéro ; sinon celui du journal du moment.
  final DateTime? jour;

  /// Le blanc sous la date.
  final double bas;

  @override
  Widget build(BuildContext context) {
    final date =
        jour ??
        context.select<FeedController, DateTime?>(
          (f) => f.articles.firstOrNull?.date.toLocal(),
        ) ??
        context.read<Horloge>().maintenant;
    return Touche(
      etiquette:
          '${AppConfig.appName}, ${dateLongue(date).toLowerCase()}, numéro '
          '${numeroDuJour(date)}, revenir à la une',
      onTap: () => revenirALaUne(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TitreDuJournal(),
          BandeDuJour(date, bas: bas),
        ],
      ),
    );
  }
}

/// La manchette en grand, avec l'air qu'il lui faut sous les commandes.
class TitreDuJournal extends StatelessWidget {
  const TitreDuJournal({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(top: 6),
    child: Center(child: Manchette(size: 33)),
  );
}

/// La date et le numéro entre deux filets, sous la manchette.
class BandeDuJour extends StatelessWidget {
  const BandeDuJour(this.jour, {super.key, this.bas = 12});
  final DateTime jour;
  final double bas;

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    final style = context.typo.rubrique.copyWith(
      fontSize: 12.5,
      color: e.titre,
    );
    return Container(
      margin: EdgeInsets.only(top: 13, bottom: bas),
      padding: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: e.titre, width: 2),
          bottom: BorderSide(color: e.titre),
        ),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 8,
        children: [
          Text(dateLongue(jour).toUpperCase(), style: style),
          Text('N° ${chiffresRomains(numeroDuJour(jour))}', style: style),
        ],
      ),
    );
  }
}

/// Le blanc des côtés sous l'en-tête, le même d'un onglet à l'autre : il ne
/// bouge pas quand on passe de l'un à l'autre.
double margeDEnTete(BuildContext context) => deuxPages(context) != null
    ? margeDePage(context)
    : margeLaterale(context).clamp(22, double.infinity);
