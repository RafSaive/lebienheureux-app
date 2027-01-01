import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../models/article.dart';
import '../models/category.dart';
import '../services/pause.dart';
import '../state/feed_controller.dart';
import '../state/horloge.dart';
import '../state/journal_controller.dart';
import '../theme.dart';
import '../util/dates.dart';
import '../widgets/feed_list.dart';
import '../widgets/journal_bits.dart';
import '../widgets/mise_en_page.dart';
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
        final ouvert = deuxPages(context) != null;
        final items = feed.articles;
        final epingle = articleDeUne(items, maintenant);
        final aLaUne = epingle != null && epingle.id != items.first.id
            ? epingle
            : null;
        final titres = [
          ?aLaUne,
          for (final a in items.skip(1))
            if (a.id != aLaUne?.id) a,
        ].take(_une - 1).toList();
        final rows = <Ligne>[];

        Widget une() => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: UneTile(article: items.first, list: items),
        );
        Widget titre(int i) => VignetteTile(
          article: titres[i],
          list: items,
          resume: i + 1 < _withResume,
          aLaUne: titres[i].id == aLaUne?.id,
        );
        if (ouvert) {
          rows.add(
            Ligne(
              (_) => EnRegard(
                gauche: une(),
                droite: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 10),
                    for (var i = 0; i < titres.length; i++) ...[
                      if (i > 0) const Filet(),
                      titre(i),
                    ],
                  ],
                ),
              ),
              [items.first, ...titres],
            ),
          );
        } else {
          rows.add(Ligne((_) => une(), [items.first]));
          for (var i = 0; i < titres.length; i++) {
            final estEpingle = titres[i].id == aLaUne?.id;
            rows
              ..add(
                Ligne(
                  (_) =>
                      estEpingle ? const SizedBox(height: 16) : const Filet(),
                ),
              )
              ..add(Ligne((_) => titre(i), [titres[i]]));
          }
        }
        rows.add(
          Ligne((_) => FiletDePage(color: context.encres.encre, margin: 22)),
        );

        // Un article déjà affiché plus haut n'est pas répété dans les blocs.
        final shown = {items.first.id, for (final a in titres) a.id};
        final blocs = <(Category, List<Article>)>[];
        for (final slug in AppConfig.homeSections) {
          final section = journal
              .section(slug)
              .where((a) => !shown.contains(a.id))
              .take(_parBloc)
              .toList();
          shown.addAll(section.map((a) => a.id));
          final category = journal.bySlug(slug);
          if (section.isEmpty || category == null) continue;
          blocs.add((category, section));
        }
        if (ouvert) {
          // Deux rubriques en regard.
          for (var i = 0; i < blocs.length; i += 2) {
            final (gauche, droite) = i + 1 < blocs.length
                ? (_bloc(blocs[i]), _bloc(blocs[i + 1]))
                // La dernière, seule : sa photo à gauche, ses titres en face.
                : (
                    _bloc(blocs[i]).take(2).toList(),
                    [
                      Ligne((_) => const SizedBox(height: 14)),
                      ..._bloc(blocs[i]).skip(2),
                    ],
                  );
            rows.add(
              Ligne(
                (_) => EnRegard(
                  gauche: _colonne(gauche),
                  droite: _colonne(droite),
                ),
                [for (final l in gauche.followedBy(droite)) ...l.articles],
              ),
            );
          }
        } else {
          for (final bloc in blocs) {
            rows.addAll(_bloc(bloc));
          }
        }

        final jours = <DateTime, List<Article>>{};
        for (final a in items) {
          if (shown.contains(a.id)) continue;
          (jours[DateUtilsJour.jour(a.date.toLocal())] ??= []).add(a);
        }
        for (final MapEntry(key: jour, value: articles) in jours.entries) {
          // Une grande photo ouvre la journée, puis revient régulièrement ; en
          // regard, les deux pages en prennent une en même temps.
          final grandes = {
            for (final (i, a) in articles.indexed)
              if (ouvert ? i ~/ 2 % 3 == 0 : i % _rythme == 0) a.id,
          };
          rows
            ..add(
              Ligne((_) => Etiquette(label: teteDeJournee(jour, maintenant))),
            )
            ..addAll(
              lignesDArticles(
                context,
                articles,
                (a) => grandes.contains(a.id)
                    ? PhotoTile(article: a, list: items)
                    : VignetteTile(article: a, list: items),
                filet: 18,
              ),
            );
        }
        return rows;
      },
    );
  }

  /// Une rubrique : sa première photo, puis ses titres.
  List<Ligne> _bloc((Category, List<Article>) bloc) {
    final (category, articles) = bloc;
    return [
      Ligne(
        (_) => Etiquette(
          label: category.name,
          onToutVoir: () => onRubrique(category.slug),
        ),
      ),
      Ligne((_) => PhotoTile(article: articles.first, list: articles), [
        articles.first,
      ]),
      for (final a in articles.skip(1)) ...[
        Ligne((_) => const Filet()),
        Ligne((_) => VignetteTile(article: a, list: articles), [a]),
      ],
    ];
  }

  static Widget _colonne(List<Ligne> lignes) => Builder(
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final l in lignes) l.construire(context)],
    ),
  );
}
