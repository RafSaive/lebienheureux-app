import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/article.dart';
import '../services/compteur.dart';
import '../state/feed_controller.dart';
import '../theme.dart';
import '../util/garde_place.dart';
import 'en_tete.dart';
import 'journal_bits.dart';
import 'mise_en_page.dart';
import 'nav_strip.dart';
import 'skeleton.dart';
import 'tiles.dart';

/// Une ligne de la liste, et les articles qu'elle montre : c'est à eux qu'on se
/// raccroche quand la mise en page change.
class Ligne {
  const Ligne(this.construire, [this.articles = const []]);

  final WidgetBuilder construire;
  final List<Article> articles;
}

/// Une suite d'articles, séparés par un filet, deux par deux quand le journal
/// est ouvert.
List<Ligne> lignesDArticles(
  BuildContext context,
  List<Article> articles,
  Widget Function(Article article) tuile, {
  double filet = 14,
}) {
  final parLigne = deuxPages(context) == null ? 1 : 2;
  return [
    for (var i = 0; i < articles.length; i += parLigne) ...[
      if (i > 0) Ligne((_) => FiletDePage(margin: filet)),
      if (i + 1 < articles.length && parLigne == 2)
        Ligne(
          (_) => EnRegard(
            gauche: tuile(articles[i]),
            droite: tuile(articles[i + 1]),
          ),
          [articles[i], articles[i + 1]],
        )
      else if (parLigne == 2)
        Ligne(
          (_) => EnRegard(gauche: tuile(articles[i]), droite: const SizedBox()),
          [articles[i]],
        )
      else
        Ligne((_) => tuile(articles[i]), [articles[i]]),
    ],
  ];
}

/// Un filet, interrompu entre les deux pages du journal ouvert.
class FiletDePage extends StatelessWidget {
  const FiletDePage({super.key, this.color, this.margin = 14});

  final Color? color;
  final double margin;

  @override
  Widget build(BuildContext context) {
    final filet = Filet(color: color, margin: margin);
    return deuxPages(context) == null
        ? filet
        : EnRegard(gauche: filet, droite: filet);
  }
}

/// Liste défilante branchée sur un [FeedController] : tirer pour actualiser,
/// chargement continu en bas, états vide / hors-ligne / erreur.
/// [rows] construit les lignes à partir des articles chargés.
class FeedList extends StatefulWidget {
  const FeedList({
    super.key,
    required this.controller,
    required this.rows,
    required this.storageKey,
    this.emptyTitle = 'Rien à lire ici pour l’instant',
    this.emptyText,
    this.onRefresh,
    this.bandeau,
    this.enTete = true,
  });

  final FeedController controller;
  final List<Ligne> Function(BuildContext context) rows;
  final String storageKey;
  final String emptyTitle;
  final String? emptyText;

  /// L'en-tête du journal en haut de la liste.
  final bool enTete;

  /// Le bandeau des rubriques, sous l'en-tête : il reste en haut quand la page
  /// défile.
  final Widget? bandeau;

  /// Ce que fait « tirer pour actualiser » (par défaut : la liste seule).
  final Future<void> Function()? onRefresh;

  @override
  State<FeedList> createState() => _FeedListState();
}

class _FeedListState extends State<FeedList> {
  /// La suite se demande trois écrans à l'avance : on ne voit pas la couture.
  static const _avance = 2600.0;

  /// Au-delà, un bouton propose de remonter.
  static const _loin = 3000.0;

  /// Jusqu'où l'on déroule, pour le compteur : un palier ne compte qu'une fois.
  static const _paliers = [40, 100, 200, 400, 1000];

  final _remonter = ValueNotifier(false);
  ScrollPosition? _position;
  int _palier = 0;

  List<Ligne> _lignes = const [];
  double? _largeur;
  late final _place = GardePlace(
    position: () => _position,
    racine: () => mounted ? context.findRenderObject() : null,
    cleDe: (rang) => _lignes.elementAtOrNull(rang)?.articles.firstOrNull?.id,
    rangDe: (id) {
      final rang = _lignes.indexWhere((l) => l.articles.any((a) => a.id == id));
      return rang < 0 ? null : rang;
    },
    hauteurDe: _hauteurDe,
    sous: () => widget.bandeau == null ? 0 : NavStrip.hauteur,
  );

  double? _hauteurDe(Object id) {
    RenderObject? tuile;
    void chercher(Element e) {
      if (tuile != null) return;
      if (e.widget case TuileArticle(:final article) when article.id == id) {
        tuile = e.renderObject;
      } else {
        e.visitChildren(chercher);
      }
    }

    if (!mounted) return null;
    context.visitChildElements(chercher);
    return switch (tuile) {
      final RenderBox b when b.attached && b.hasSize =>
        b.localToGlobal(Offset.zero, ancestor: context.findRenderObject()).dy,
      _ => null,
    };
  }

  @override
  void initState() {
    super.initState();
    _palier = _paliersPasses;
    widget.controller.addListener(_surSuite);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final largeur = MediaQuery.sizeOf(context).width;
    if (_largeur != null && _largeur != largeur) _place.garder();
    _largeur = largeur;
  }

  @override
  void didUpdateWidget(FeedList avant) {
    super.didUpdateWidget(avant);
    if (avant.controller == widget.controller) return;
    avant.controller.removeListener(_surSuite);
    widget.controller.addListener(_surSuite);
    _palier = _paliersPasses;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_surSuite);
    _remonter.dispose();
    super.dispose();
  }

  int get _paliersPasses {
    final n = widget.controller.articles.length;
    return _paliers.where((p) => n >= p).length;
  }

  void _surSuite() {
    while (_palier < _paliersPasses) {
      context.read<Compteur>().defilement(_paliers[_palier++]);
    }
  }

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    if (n.context case final c?) _position = Scrollable.maybeOf(c)?.position;
    _remonter.value = n.metrics.pixels > _loin;
    // Après une panne de réseau, on attend un nouveau geste.
    final c = widget.controller;
    if (n.metrics.extentAfter < _avance &&
        (!c.suiteEnPanne || n is ScrollStartNotification)) {
      c.loadMore();
    }
    return false;
  }

  /// Une liste trop courte pour défiler demande sa suite d'elle-même.
  bool _onTaille(ScrollMetricsNotification n) {
    final c = widget.controller;
    if (n.metrics.axis == Axis.vertical) {
      _position = Scrollable.maybeOf(n.context)?.position;
    }
    if (n.metrics.axis == Axis.vertical &&
        n.metrics.maxScrollExtent <= 0 &&
        !c.suiteEnPanne) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) c.loadMore();
      });
    }
    return false;
  }

  void _enHaut() {
    final p = _position;
    if (p == null) return;
    HapticFeedback.lightImpact();
    // De très loin, on saute l'essentiel et on finit en douceur.
    if (p.pixels > 1600) p.jumpTo(1600);
    p.animateTo(
      0,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  }

  Widget _manchette(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: margeDEnTete(context)),
    // Le bandeau porte déjà son blanc.
    child: EnDeux(debut: [EnTete(bas: widget.bandeau == null ? 12 : 0)]),
  );

  List<Widget> _enTete(BuildContext context) => [
    if (widget.enTete) SliverToBoxAdapter(child: _manchette(context)),
    if (widget.bandeau case final bandeau?)
      SliverPersistentHeader(pinned: true, delegate: _Bandeau(bandeau)),
  ];

  Future<void> _refresh() async {
    HapticFeedback.lightImpact();
    await (widget.onRefresh ?? widget.controller.refresh)();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;

    if (c.articles.isEmpty) {
      if (c.loading) {
        return Column(
          children: [
            if (widget.enTete) _manchette(context),
            ?widget.bandeau,
            const Expanded(child: UneSkeleton()),
          ],
        );
      }
      return RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            ..._enTete(context),
            SliverToBoxAdapter(
              child: EnDeux(
                debut: [
                  if (c.error != null)
                    CapybaraMessage(
                      title: 'Pas de réseau dans la pièce ?',
                      text:
                          '${c.error}\nLe journal arrive dès que la connexion '
                          'revient.',
                      action: 'Réessayer',
                      onAction: c.refresh,
                    )
                  else
                    CapybaraMessage(
                      title: widget.emptyTitle,
                      text: widget.emptyText,
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final rows = _lignes = widget.rows(context);
    // Tout s'aligne sous l'en-tête.
    final marge = widget.enTete ? margeDEnTete(context) : margeDePage(context);
    return RefreshIndicator(
      onRefresh: _refresh,
      child: NotificationListener<ArticleTouche>(
        onNotification: (n) {
          _place.toucher(n.id, n.tuile);
          return false;
        },
        child: Stack(
          children: [
            NotificationListener<ScrollMetricsNotification>(
              onNotification: _onTaille,
              child: NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: CustomScrollView(
                  key: PageStorageKey(widget.storageKey),
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    ..._enTete(context),
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(marge, 4, marge, 32),
                      sliver: SliverList.builder(
                        itemCount: rows.length + 1,
                        itemBuilder: (context, i) => i < rows.length
                            ? rows[i].construire(context)
                            : EnDeux(debut: [_footer(c)]),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              right: 14,
              bottom: 14,
              child: ValueListenableBuilder(
                valueListenable: _remonter,
                builder: (context, loin, bouton) => AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: loin ? bouton : const SizedBox.shrink(),
                ),
                child: _EnHaut(onTap: _enHaut),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _footer(FeedController c) {
    if (c.loadingMore || (c.loading && c.offline)) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    final text = c.offline
        ? 'Hors-ligne : voici l’édition gardée sous le coude.'
        : c.suiteEnPanne
        ? 'La suite n’est pas arrivée.'
        : c.hasMore
        ? ''
        : 'Fin du rouleau : vous avez tout lu !';
    if (text.isEmpty) return const SizedBox(height: 48);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: context.typo.chapo.copyWith(
              fontSize: 17,
              color: context.encres.encrePale,
            ),
          ),
          if (c.suiteEnPanne)
            TextButton(onPressed: c.loadMore, child: const Text('Réessayer')),
        ],
      ),
    );
  }
}

/// Revenir à la première page, quand on est descendu loin.
class _EnHaut extends StatelessWidget {
  const _EnHaut({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Revenir en haut',
    onPressed: onTap,
    icon: const Icon(Icons.arrow_upward_rounded, size: 24),
    style: IconButton.styleFrom(
      backgroundColor: context.encres.plein,
      foregroundColor: context.encres.surPlein,
      minimumSize: const Size.square(48),
      elevation: 3,
      shadowColor: Colors.black,
    ),
  );
}

/// Le bandeau des rubriques, sans trait sous l'en-tête. Un filet fin le sépare
/// de la page seulement quand elle passe dessous.
class _Bandeau extends SliverPersistentHeaderDelegate {
  const _Bandeau(this.bandeau);
  final Widget bandeau;

  @override
  double get minExtent => NavStrip.hauteur;
  @override
  double get maxExtent => NavStrip.hauteur;

  @override
  Widget build(BuildContext context, double monte, bool chevauche) =>
      DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: monte > 0 ? context.encres.filet : Colors.transparent,
            ),
          ),
        ),
        child: bandeau,
      );

  @override
  bool shouldRebuild(_Bandeau avant) => avant.bandeau != bandeau;
}
