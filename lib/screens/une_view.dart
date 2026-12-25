import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../state/feed_controller.dart';
import '../state/horloge.dart';
import '../state/journal_controller.dart';
import '../theme.dart';
import '../util/dates.dart';
import '../widgets/feed_list.dart';
import '../widgets/journal_bits.dart';
import '../widgets/tiles.dart';

/// La une, mise en page comme celle du site : l'article principal, les titres
/// suivants, les blocs de rubrique, puis les jours précédents, un par un, sans
/// fin.
class UneView extends StatelessWidget {
  const UneView({super.key, required this.onRubrique});

  /// Appelé par « Tout voir › » avec le slug de la rubrique.
  final ValueChanged<String> onRubrique;

  static const _withResume = 3;
  static const _une = 6;
  static const _parBloc = 4;

  /// Dans une journée, une grande photo tous les cinq articles.
  static const _rythme = 5;

  @override
  Widget build(BuildContext context) {
    final feed = context.watch<FeedController>();
    final journal = context.watch<JournalController>();
    final maintenant = context.watch<Horloge>().maintenant;

    return FeedList(
      controller: feed,
      storageKey: 'une',
      onRefresh: () => Future.wait([feed.refresh(), journal.refresh()]),
      rows: (context) {
        final items = feed.articles;
        final rows = <WidgetBuilder>[];

        rows.add(
          (_) => Padding(
            padding: const EdgeInsets.only(top: 12),
            child: UneTile(article: items.first, list: items),
          ),
        );
        for (var i = 1; i < items.length && i < _une; i++) {
          rows.add((_) => const Filet());
          rows.add(
            (_) => TitreTile(
              article: items[i],
              list: items,
              resume: i < _withResume,
            ),
          );
        }
        rows.add((_) => Filet(color: context.encres.encre, margin: 22));

        // Un article déjà affiché plus haut n'est pas répété dans les blocs.
        final shown = {for (final a in items.take(_une)) a.id};
        for (final slug in AppConfig.homeSections) {
          final section = journal
              .section(slug)
              .where((a) => !shown.contains(a.id))
              .take(_parBloc)
              .toList();
          shown.addAll(section.map((a) => a.id));
          final category = journal.bySlug(slug);
          if (section.isEmpty || category == null) continue;
          rows.add(
            (_) => Etiquette(
              label: category.name,
              onToutVoir: () => onRubrique(slug),
            ),
          );
          rows.add((_) => PhotoTile(article: section.first, list: section));
          for (final a in section.skip(1)) {
            rows.add((_) => const Filet());
            rows.add((_) => TitreTile(article: a, list: section));
          }
        }

        DateTime? jour;
        var rang = 0;
        for (final a in items.skip(_une)) {
          if (shown.contains(a.id)) continue;
          final sien = DateUtilsJour.jour(a.date.toLocal());
          if (sien != jour) {
            jour = sien;
            rang = 0;
            rows.add((_) => Etiquette(label: teteDeJournee(sien, maintenant)));
          } else {
            rows.add((_) => const Filet(margin: 18));
          }
          rows.add(
            rang % _rythme == 0
                ? (_) => PhotoTile(article: a, list: items)
                : (_) => VignetteTile(article: a, list: items),
          );
          rang++;
        }
        return rows;
      },
    );
  }
}
