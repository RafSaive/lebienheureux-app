import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/article.dart';
import '../services/local_store.dart';
import '../services/wp_api.dart';
import '../state/dossiers_controller.dart';
import '../state/feed_controller.dart';
import '../state/memoire.dart';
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
    final memoire = Provider.of<Memoire?>(context);
    bool lu(Article a) => memoire?.lecture(a.id) != null;
    final suite = items.skip(1).toList();
    final dernierNouveau =
        (_enArrivant?.nouveauxEpisodes ?? 0) > 0 ||
        (memoire != null && memoire.estNouveauNonLu(items.first));

    return [
      _DernierEpisode(
        article: items.first,
        liste: items,
        nouveau: dernierNouveau,
        pale: lu(items.first),
      ),
      if (suite.isNotEmpty) const SizedBox(height: 20),
      for (final (i, a) in suite.indexed)
        _Episode(
          article: a,
          liste: items,
          premier: i == 0,
          dernier: i == suite.length - 1,
          pale: lu(a),
        ),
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

/// Le dernier épisode du dossier, mis en tête de la chronologie.
class _DernierEpisode extends StatelessWidget {
  const _DernierEpisode({
    required this.article,
    required this.liste,
    required this.nouveau,
    required this.pale,
  });

  final Article article;
  final List<Article> liste;
  final bool nouveau;
  final bool pale;

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    final typo = context.typo;
    final photo = article.imageUrl ?? article.thumbUrl;
    return Material(
      color: e.papierCreux,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: e.rouge, width: 3),
            left: BorderSide(color: e.filet),
            right: BorderSide(color: e.filet),
            bottom: BorderSide(color: e.filet),
          ),
        ),
        child: Touche(
          onTap: () => openArticle(context, liste, article),
          splashColor: e.papier,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'DERNIER ÉPISODE',
                      style: typo.signe.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                    if (nouveau) const PastilleRouge('NOUVEAU'),
                  ],
                ),
                if (photo != null) ...[
                  const SizedBox(height: 10),
                  Opacity(
                    opacity: pale ? AvecVignette.palie : 1,
                    child: ArticleImage(
                      url: photo,
                      semanticLabel: article.imageAlt,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Text(signeDate(article.date), style: typo.credit),
                const SizedBox(height: 4),
                Text(
                  article.title,
                  style: typo.titreCarte.copyWith(
                    fontSize: 22,
                    color: pale ? e.encrePale : null,
                  ),
                ),
                if (article.excerpt.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    article.excerpt,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: typo.resume.copyWith(
                      color: pale ? e.encrePale : null,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  'Lire l’épisode ›',
                  style: typo.bouton.copyWith(color: e.rouge, fontSize: 14),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Un épisode sur le fil chronologique rouge, avec date complète et vignette.
class _Episode extends StatelessWidget {
  const _Episode({
    required this.article,
    required this.liste,
    required this.premier,
    required this.dernier,
    required this.pale,
  });

  final Article article;
  final List<Article> liste;
  final bool premier;
  final bool dernier;
  final bool pale;

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    final typo = context.typo;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 22,
            child: CustomPaint(
              painter: _FilChrono(
                couleur: e.rouge,
                trait: e.rouge.withValues(alpha: 0.45),
                haut: !premier,
                bas: !dernier,
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: dernier ? 0 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Touche(
                    onTap: () => openArticle(context, liste, article),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          signeDate(article.date),
                          style: typo.signe.copyWith(
                            fontWeight: FontWeight.w700,
                            color: pale ? e.encrePale : null,
                          ),
                        ),
                        const SizedBox(height: 6),
                        AvecVignette(
                          article: article,
                          pale: pale,
                          child: Text(
                            article.title,
                            style: typo.titreCarte.copyWith(
                              color: pale ? e.encrePale : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!dernier)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Divider(color: e.filet, height: 1),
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

class _FilChrono extends CustomPainter {
  const _FilChrono({
    required this.couleur,
    required this.trait,
    required this.haut,
    required this.bas,
  });

  final Color couleur;
  final Color trait;
  final bool haut;
  final bool bas;

  static const _centrePoint = 8.0;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2 - 2;
    final ligne = Paint()
      ..color = trait
      ..strokeWidth = 2;
    if (haut) {
      canvas.drawLine(Offset(x, 0), Offset(x, _centrePoint), ligne);
    }
    if (bas) {
      canvas.drawLine(Offset(x, _centrePoint), Offset(x, size.height), ligne);
    }
    canvas.drawCircle(Offset(x, _centrePoint), 4.5, Paint()..color = couleur);
  }

  @override
  bool shouldRepaint(_FilChrono avant) =>
      avant.couleur != couleur ||
      avant.trait != trait ||
      avant.haut != haut ||
      avant.bas != bas;
}
