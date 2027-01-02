import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../models/article.dart';
import '../models/category.dart';
import '../services/pause.dart';
import '../state/dossiers_controller.dart';
import '../state/feed_controller.dart';
import '../state/horloge.dart';
import '../state/journal_controller.dart';
import '../state/memoire.dart';
import '../theme.dart';
import '../util/dates.dart';
import '../widgets/dossier_carte.dart';
import '../widgets/feed_list.dart';
import '../widgets/journal_bits.dart';
import '../widgets/mise_en_page.dart';
import '../widgets/tiles.dart';
import 'dossier_screen.dart';

/// La une, mise en page comme celle du site : l'article principal, les titres
/// suivants, les blocs de rubrique, puis les jours précédents, un par un, sans
/// fin.
class UneView extends StatelessWidget {
  const UneView({super.key, required this.onRubrique, this.bandeau});

  /// Les rubriques, sous l'en-tête.
  final Widget? bandeau;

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
    final dossiersCtrl = Provider.of<DossiersController?>(context);
    final memoire = context.watch<Memoire>();
    final maintenant = context.watch<Horloge>().maintenant;

    bool lu(Article a) => memoire.lecture(a.id) != null;
    String? pastille(Article a) => memoire.pastille(a, maintenant);

    return FeedList(
      controller: feed,
      bandeau: bandeau,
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

        final nouveaux = items.where(memoire.estNouveau).length;
        final nonLus = items.where(memoire.estNouveauNonLu).length;
        // Où placer le repère « Vous en étiez là » parmi les titres de tête.
        int? repereAvant;
        if (memoire.derniereVisite != null && memoire.estNouveau(items.first)) {
          for (var i = 0; i < titres.length; i++) {
            if (titres[i].id == aLaUne?.id) continue;
            if (!memoire.estNouveau(titres[i])) {
              repereAvant = i;
              break;
            }
          }
        }

        Widget une() => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              UneTile(
                article: items.first,
                list: items,
                pastille: pastille(items.first),
                pale: lu(items.first),
              ),
              if (nouveaux > 0) _DepuisVisite(nonLus: nonLus),
            ],
          ),
        );
        Widget titre(int i) => VignetteTile(
          article: titres[i],
          list: items,
          resume: i + 1 < _withResume,
          aLaUne: titres[i].id == aLaUne?.id,
          pastille: pastille(titres[i]),
          pale: lu(titres[i]),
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
                      if (repereAvant == i)
                        const _RepereVisite()
                      else if (i > 0)
                        const Filet(),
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
                  (_) => repereAvant == i
                      ? const _RepereVisite()
                      : estEpingle
                      ? const SizedBox(height: 16)
                      : const Filet(),
                ),
              )
              ..add(Ligne((_) => titre(i), [titres[i]]));
          }
        }
        rows.add(
          Ligne((_) => FiletDePage(color: context.encres.encre, margin: 22)),
        );

        final dossiersUne =
            dossiersCtrl?.dossiers.take(4).toList() ?? const <Dossier>[];
        if (dossiersUne.isNotEmpty) {
          bool aNouvelEpisode(Dossier d) =>
              d.nouveauxEpisodes > 0 ||
              items.any(
                (a) =>
                    (a.categoryIds.contains(d.id) ||
                        a.categories.contains(d.nom)) &&
                    (memoire.estNouveauNonLu(a) ||
                        maintenant.difference(a.date).inHours < 24),
              );
          rows.add(
            Ligne(
              (_) => Etiquette(
                label: 'Nos dossiers',
                action: 'TOUS LES DOSSIERS ›',
                onToutVoir: () => onRubrique(DossiersController.slugRacine),
              ),
            ),
          );
          if (ouvert) {
            for (var i = 0; i < dossiersUne.length; i += 2) {
              if (i > 0) rows.add(Ligne((_) => const SizedBox(height: 12)));
              final g = dossiersUne[i];
              final dr = i + 1 < dossiersUne.length ? dossiersUne[i + 1] : null;
              rows.add(
                Ligne(
                  (c) => EnRegard(
                    gauche: CarteDossier(
                      dossier: g,
                      nouvelEpisode: aNouvelEpisode(g),
                      onTap: () => ouvrirDossier(c, g.id),
                    ),
                    droite: dr == null
                        ? const SizedBox()
                        : CarteDossier(
                            dossier: dr,
                            nouvelEpisode: aNouvelEpisode(dr),
                            onTap: () => ouvrirDossier(c, dr.id),
                          ),
                  ),
                ),
              );
            }
          } else {
            rows.add(
              Ligne(
                (_) => _RubanDossiers(
                  dossiers: dossiersUne,
                  nouvelEpisode: aNouvelEpisode,
                ),
              ),
            );
          }
        }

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
                ? (
                    _bloc(blocs[i], pastille, lu),
                    _bloc(blocs[i + 1], pastille, lu),
                  )
                // La dernière, seule : sa photo à gauche, ses titres en face.
                : (
                    _bloc(blocs[i], pastille, lu).take(2).toList(),
                    [
                      Ligne((_) => const SizedBox(height: 14)),
                      ..._bloc(blocs[i], pastille, lu).skip(2),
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
            rows.addAll(_bloc(bloc, pastille, lu));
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
                    ? PhotoTile(
                        article: a,
                        list: items,
                        pastille: pastille(a),
                        pale: lu(a),
                      )
                    : VignetteTile(
                        article: a,
                        list: items,
                        pastille: pastille(a),
                        pale: lu(a),
                      ),
                filet: 18,
              ),
            );
        }
        return rows;
      },
    );
  }

  /// Une rubrique : sa première photo, puis ses titres avec vignette.
  List<Ligne> _bloc(
    (Category, List<Article>) bloc,
    String? Function(Article) pastille,
    bool Function(Article) lu,
  ) {
    final (category, articles) = bloc;
    return [
      Ligne(
        (_) => Etiquette(
          label: category.name,
          onToutVoir: () => onRubrique(category.slug),
        ),
      ),
      Ligne(
        (_) => PhotoTile(
          article: articles.first,
          list: articles,
          pastille: pastille(articles.first),
          pale: lu(articles.first),
        ),
        [articles.first],
      ),
      for (final a in articles.skip(1)) ...[
        Ligne((_) => const Filet()),
        Ligne(
          (_) => VignetteTile(
            article: a,
            list: articles,
            pastille: pastille(a),
            pale: lu(a),
          ),
          [a],
        ),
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

/// « 3 nouveaux articles depuis votre dernière visite », sous la photo de une.
class _DepuisVisite extends StatelessWidget {
  const _DepuisVisite({required this.nonLus});

  final int nonLus;

  @override
  Widget build(BuildContext context) {
    final texte = nonLus == 0
        ? 'Vous avez tout lu depuis votre dernière visite. Bonne pause\u00a0!'
        : nonLus == 1
        ? '1 nouvel article depuis votre dernière visite'
        : '$nonLus nouveaux articles depuis votre dernière visite';
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        texte,
        style: context.typo.signe.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Repère discret entre les nouveaux articles et ceux de la visite précédente.
class _RepereVisite extends StatelessWidget {
  const _RepereVisite();

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        children: [
          Expanded(child: Divider(color: e.rouge, height: 1)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              'VOUS EN ÉTIEZ LÀ',
              style: context.typo.signe.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
          ),
          Expanded(child: Divider(color: e.rouge, height: 1)),
        ],
      ),
    );
  }
}

/// Ruban horizontal des dossiers en une : glissable en taille classique,
/// empilé en grands caractères pour garder une lecture confortable.
class _RubanDossiers extends StatelessWidget {
  const _RubanDossiers({required this.dossiers, required this.nouvelEpisode});

  final List<Dossier> dossiers;
  final bool Function(Dossier) nouvelEpisode;

  @override
  Widget build(BuildContext context) {
    final grand = MediaQuery.textScalerOf(context).scale(10) > 12;
    if (grand || dossiers.length == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, d) in dossiers.indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            CarteDossier(
              dossier: d,
              nouvelEpisode: nouvelEpisode(d),
              onTap: () => ouvrirDossier(context, d.id),
            ),
          ],
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, c) {
        final largeur = (c.maxWidth * 0.78).clamp(220.0, 320.0);
        return SingleChildScrollView(
          // Sans clé à lui, le ruban reprend la position verticale de la page.
          key: const PageStorageKey('ruban-dossiers'),
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, d) in dossiers.indexed) ...[
                  if (i > 0) const SizedBox(width: 12),
                  SizedBox(
                    width: largeur,
                    child: CarteDossier(
                      dossier: d,
                      nouvelEpisode: nouvelEpisode(d),
                      etendre: true,
                      onTap: () => ouvrirDossier(context, d.id),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
