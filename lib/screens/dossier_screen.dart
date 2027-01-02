import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/article.dart';
import '../models/etat_des_lieux.dart';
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

/// Un dossier : sa chronologie d'abord, la plus récente en tête, avec l'état des
/// lieux plié au-dessus. Journal ouvert, les deux sont en regard.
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

  /// L'état des lieux peut tenir sur dix écrans : il attend d'être demandé.
  bool _etatOuvert = false;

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
        onglet: 'dossiers',
        enfants: [CapybaraMessage(title: 'Ce dossier n’est plus en rayon')],
      );
    }
    return Ecran(
      titre: 'Dossier',
      onglet: 'dossiers',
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
            enTete: true,
            haut: 0,
            bas: 40,
            debut: _entete(context, dossier),
            suite: [
              const Etiquette(label: 'La chronologie'),
              ..._chronologie(context, dossier.categorie.count),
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
        const SizedBox(height: 6),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: d.categorie.compteur,
                style: typo.titreArticle.copyWith(
                  fontSize: 30,
                  color: context.encres.rouge,
                ),
              ),
              TextSpan(text: '  ${d.categorie.compteurLegende}'),
            ],
          ),
          style: typo.resume,
        ),
      ],
      if (!etat.vide) ...[
        const SizedBox(height: 16),
        if (deuxPages(context) != null)
          ..._etatDesLieux(context, etat)
        else
          _EtatPlie(
            etat: etat,
            ouvert: _etatOuvert,
            onTap: () => setState(() => _etatOuvert = !_etatOuvert),
            enfants: _etatDesLieux(context, etat),
          ),
      ],
    ];
  }

  List<Widget> _etatDesLieux(BuildContext context, EtatDesLieux etat) {
    final typo = context.typo;
    final avant = _enArrivant;
    return [
      if (etat.intro.isNotEmpty)
        Text(etat.intro, style: typo.resume.copyWith(fontSize: 17)),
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

  List<Widget> _chronologie(BuildContext context, int nombre) {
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
    final dernierNouveau =
        (_enArrivant?.nouveauxEpisodes ?? 0) > 0 ||
        (memoire != null && memoire.estNouveauNonLu(items.first));
    final total = math.max(nombre, items.length);

    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Text(
          total == 1
              ? 'Un seul épisode pour l’instant.'
              : '$total épisodes, le plus récent en premier.',
          style: context.typo.note,
        ),
      ),
      for (final (i, a) in items.indexed)
        _Episode(
          article: a,
          liste: items,
          numero: total - i,
          premier: i == 0,
          dernier: i == items.length - 1,
          nouveau: i == 0 && dernierNouveau,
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

/// L'état des lieux, plié : une ligne dit ce qu'on y trouve.
class _EtatPlie extends StatelessWidget {
  const _EtatPlie({
    required this.etat,
    required this.ouvert,
    required this.onTap,
    required this.enfants,
  });

  final EtatDesLieux etat;
  final bool ouvert;
  final VoidCallback onTap;
  final List<Widget> enfants;

  String get _contenu {
    final f = etat.faits.length;
    final q = etat.questions.length;
    return [
      if (f > 0) f == 1 ? '1 fait' : '$f faits',
      if (q > 0) q == 1 ? '1 question ouverte' : '$q questions ouvertes',
    ].join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    final typo = context.typo;
    final contenu = _contenu;
    return DecoratedBox(
      decoration: BoxDecoration(border: Border.all(color: e.filet)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            expanded: ouvert,
            child: Material(
              color: e.papierCreux,
              child: Touche(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'L’essentiel du dossier',
                              style: typo.titreCarte.copyWith(fontSize: 18),
                            ),
                            if (contenu.isNotEmpty)
                              Text(contenu, style: typo.note),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        ouvert ? Icons.expand_less : Icons.expand_more,
                        color: e.rouge,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (ouvert)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...enfants,
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: onTap,
                      child: Text(
                        'REPLIER',
                        style: typo.bouton.copyWith(color: e.rouge),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Un épisode sur le fil rouge : son numéro, sa date, son titre. Le plus récent
/// ouvre le fil avec sa grande photo.
class _Episode extends StatelessWidget {
  const _Episode({
    required this.article,
    required this.liste,
    required this.numero,
    required this.premier,
    required this.dernier,
    required this.nouveau,
    required this.pale,
  });

  final Article article;
  final List<Article> liste;
  final int numero;
  final bool premier;
  final bool dernier;
  final bool nouveau;
  final bool pale;

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    final typo = context.typo;
    final encre = pale ? e.encrePale : null;
    final photo = article.imageUrl ?? article.thumbUrl;
    final titre = Text(
      article.title,
      style: typo.titreCarte.copyWith(
        fontSize: premier ? 22 : null,
        color: encre,
      ),
    );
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
              padding: EdgeInsets.only(bottom: dernier ? 0 : 20),
              child: Touche(
                onTap: () => openArticle(context, liste, article),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (nouveau) const PastilleRouge('NOUVEAU'),
                        Text(
                          '${premier ? 'DERNIER ÉPISODE' : 'ÉPISODE $numero'}'
                          ' · ${signeDate(article.date)}',
                          style: typo.signe.copyWith(
                            fontWeight: FontWeight.w700,
                            color: encre,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (!premier)
                      AvecVignette(article: article, pale: pale, child: titre)
                    else ...[
                      if (photo != null) ...[
                        Opacity(
                          opacity: pale ? AvecVignette.palie : 1,
                          child: ArticleImage(
                            url: photo,
                            semanticLabel: article.imageAlt,
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      titre,
                      if (article.excerpt.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          article.excerpt,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: typo.resume.copyWith(color: encre),
                        ),
                      ],
                    ],
                  ],
                ),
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
