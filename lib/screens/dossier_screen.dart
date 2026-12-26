import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/article.dart';
import '../services/local_store.dart';
import '../services/wp_api.dart';
import '../state/dossiers_controller.dart';
import '../state/feed_controller.dart';
import '../theme.dart';
import '../util/dates.dart';
import '../widgets/ecran.dart';
import '../widgets/journal_bits.dart';
import '../widgets/mise_en_page.dart';
import '../widgets/tiles.dart';
import 'dossiers_view.dart';
import '../widgets/touche.dart';

void ouvrirDossier(BuildContext context, int id) =>
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => DossierScreen(id: id)));

/// Un dossier : où en est-on, les questions ouvertes, puis la chronologie.
class DossierScreen extends StatefulWidget {
  const DossierScreen({super.key, required this.id});

  final int id;

  @override
  State<DossierScreen> createState() => _DossierScreenState();
}

class _DossierScreenState extends State<DossierScreen> {
  late final FeedController _episodes;
  late final DossiersController _dossiers;

  /// Ce qui était nouveau en arrivant : ça le reste tant que la page est
  /// ouverte.
  Dossier? _enArrivant;

  @override
  void initState() {
    super.initState();
    _dossiers = context.read<DossiersController>();
    _enArrivant = _dossiers.parId(widget.id);
    _episodes = FeedController(
      context.read<WpApi>(),
      context.read<LocalStore>(),
      categoryId: widget.id,
      cacheKey: 'cat:${widget.id}',
    )..start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final d = _enArrivant;
      if (d != null) _dossiers.marquerVu(d);
    });
  }

  @override
  void dispose() {
    _episodes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dossier = context.watch<DossiersController>().parId(widget.id);
    if (dossier == null) {
      return const Ecran(
        titre: 'Dossier',
        enfants: [CapybaraMessage(title: 'Ce dossier n’est plus en rayon')],
      );
    }
    return Ecran(
      titre: 'Dossier',
      actions: [BoutonSuivre(dossier: dossier)],
      corps: ListenableBuilder(
        listenable: _episodes,
        builder: (context, _) => NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.extentAfter < 600) _episodes.loadMore();
            return false;
          },
          child: DoublePage(
            nom: 'dossier-${widget.id}',
            haut: 20,
            bas: 40,
            debut: _entete(context, dossier),
            suite: [
              const Etiquette(label: 'La chronologie'),
              ..._chronologie(context),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _entete(BuildContext context, Dossier d) {
    final typo = context.typo;
    final etat = d.etat;
    final avant = _enArrivant;
    return [
      Text(d.nom, style: typo.titreArticle),
      if (avant != null)
        if (resumeNouveautes(avant) case final nouveau?) ...[
          const SizedBox(height: 8),
          Text(
            nouveau,
            style: typo.signe.copyWith(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      if (d.categorie.compteur.isNotEmpty) ...[
        const SizedBox(height: 16),
        Encart(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                d.categorie.compteur,
                style: typo.titreArticle.copyWith(
                  fontSize: 38,
                  color: context.encres.rouge,
                ),
              ),
              Text(d.categorie.compteurLegende, style: typo.resume),
            ],
          ),
        ),
      ],
      if (etat.intro.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text(etat.intro, style: typo.resume.copyWith(fontSize: 17)),
      ],
      if (etat.faits.isNotEmpty) ...[
        const Etiquette(label: 'Où en est-on'),
        for (final f in etat.faits)
          _Point(texte: f, nouveau: avant?.estNouveau(f) ?? false),
      ],
      if (etat.questions.isNotEmpty) ...[
        const Etiquette(label: 'Les questions ouvertes'),
        for (final q in etat.questions)
          _Point(texte: q, puce: '?', nouveau: avant?.estNouveau(q) ?? false),
      ],
      if (etat.miseAJour.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(etat.miseAJour, style: typo.credit),
        ),
    ];
  }

  List<Widget> _chronologie(BuildContext context) {
    final items = _episodes.articles;
    if (items.isEmpty) {
      return [
        if (_episodes.loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else
          Text(
            _episodes.error ?? 'Aucun épisode pour l’instant.',
            style: context.typo.resume,
          ),
      ];
    }
    return [
      for (final (i, a) in items.indexed) ...[
        if (i > 0) const Filet(margin: 12),
        _Episode(article: a, liste: items),
      ],
      if (_episodes.loadingMore)
        const Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: CircularProgressIndicator()),
        ),
    ];
  }
}

class _Point extends StatelessWidget {
  const _Point({required this.texte, this.puce = '•', this.nouveau = false});

  final String texte;
  final String puce;
  final bool nouveau;

  @override
  Widget build(BuildContext context) {
    final typo = context.typo;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 22,
            child: Text(
              puce,
              style: typo.titreCarte.copyWith(color: context.encres.rouge),
            ),
          ),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  if (nouveau)
                    TextSpan(
                      text: 'NOUVEAU  ',
                      style: typo.signe.copyWith(fontWeight: FontWeight.w700),
                    ),
                  TextSpan(text: texte),
                ],
              ),
              style: typo.resume.copyWith(fontSize: 16.5),
            ),
          ),
        ],
      ),
    );
  }
}

/// Un épisode, date dans la marge.
class _Episode extends StatelessWidget {
  const _Episode({required this.article, required this.liste});

  final Article article;
  final List<Article> liste;

  @override
  Widget build(BuildContext context) {
    final d = article.date.toLocal();
    return Touche(
      onTap: () => openArticle(context, liste, article),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: MediaQuery.textScalerOf(context).scale(62),
            child: Text(
              jourMois(d).replaceFirst(' ', '\n'),
              style: context.typo.signe.copyWith(fontSize: 13, height: 1.35),
            ),
          ),
          Expanded(child: Text(article.title, style: context.typo.titreCarte)),
        ],
      ),
    );
  }
}
