import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show Drag;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../models/article.dart';
import '../ecoute/ecoute_controller.dart';
import '../services/compteur.dart';
import '../services/liens.dart';
import '../services/partage.dart';
import '../services/prolonger.dart';
import '../services/wp_api.dart';
import '../state/dossiers_controller.dart';
import '../state/favorites_controller.dart';
import '../state/feed_controller.dart';
import '../state/horloge.dart';
import '../state/journal_controller.dart';
import '../state/memoire.dart';
import '../state/reglages.dart';
import '../theme.dart';
import '../util/chrono.dart';
import '../util/dates.dart';
import '../util/garde_place.dart';
import '../widgets/article_html.dart';
import '../widgets/barre_ecoute.dart';
import '../widgets/carte_phrase.dart';
import '../widgets/courrier_capybara.dart';
import '../widgets/ecran.dart';
import '../widgets/journal_bits.dart';
import '../widgets/manchette.dart';
import '../widgets/mise_en_page.dart';
import '../widgets/tiles.dart';
import 'dossier_screen.dart';
import 'dossiers_view.dart';
import '../widgets/touche.dart';

/// Lecture d'articles : on glisse latéralement vers l'article suivant ou
/// précédent de la liste d'où l'on vient.
class ArticleReader extends StatefulWidget {
  const ArticleReader({
    super.key,
    required this.articles,
    this.initialIndex = 0,
  });

  final List<Article> articles;
  final int initialIndex;

  @override
  State<ArticleReader> createState() => _ArticleReaderState();
}

class _ArticleReaderState extends State<ArticleReader> {
  late final PageController _pages = PageController(
    initialPage: widget.initialIndex,
  );
  late int _index = widget.initialIndex;

  Article get _current => widget.articles[_index];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _precacheAround(_index);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// Télécharge à l'avance les images des articles voisins.
  void _precacheAround(int index) {
    for (final i in [index - 1, index + 1]) {
      if (i < 0 || i >= widget.articles.length) continue;
      final url = widget.articles[i].imageUrl;
      if (url != null) {
        precacheImage(CachedNetworkImageProvider(url), context).ignore();
      }
    }
  }

  void _goTo(int index) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(index);
      return;
    }
    _pages.animateToPage(
      index,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final favorites = context.watch<FavoritesController>();
    final saved = favorites.contains(_current.id);

    // Sur l'iPhone Duo, l'heure et la caméra tiennent une colonne sur le côté :
    // les commandes les y rejoignent, et l'article prend toute la hauteur.
    final cote = colonneDuSysteme(context);
    final commandes = [
      IconButton(
        tooltip: 'Taille du texte',
        icon: const Icon(Icons.text_fields),
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          builder: (_) => const _TextSizeSheet(),
        ),
      ),
      IconButton(
        tooltip: saved
            ? 'Retirer des favoris'
            : 'Garder pour la prochaine pause',
        icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
        color: saved ? context.encres.rouge : null,
        onPressed: () {
          HapticFeedback.lightImpact();
          favorites.toggle(_current);
        },
      ),
      Builder(
        builder: (context) => IconButton(
          tooltip: 'Partager',
          icon: const Icon(Icons.ios_share),
          onPressed: () => envoyerArticle(context, _current),
        ),
      ),
    ];

    return Scaffold(
      appBar: cote != null
          ? null
          : BarreDeTitre(
              contenu: const Manchette(size: 21, logo: false),
              actions: commandes,
            ),
      body: Cadre(
        cote: cote,
        colonne: cote == null
            ? null
            : ColonneCommandes(
                cote: cote,
                haut: const [BackButton()],
                bas: commandes,
              ),
        child: PageView.builder(
          controller: _pages,
          itemCount: widget.articles.length,
          onPageChanged: (i) {
            setState(() => _index = i);
            _precacheAround(i);
          },
          itemBuilder: (context, i) => ArticleView(
            key: ValueKey(widget.articles[i].id),
            article: widget.articles[i],
            next: i + 1 < widget.articles.length
                ? widget.articles[i + 1]
                : null,
            onNext: () => _goTo(i + 1),
            pages: _pages,
            affiche: i == _index,
          ),
        ),
      ),
      bottomNavigationBar: const BarreEcoute(seule: true),
    );
  }
}

class ArticleView extends StatefulWidget {
  const ArticleView({
    super.key,
    required this.article,
    this.next,
    this.onNext,
    this.pages,
    this.affiche = true,
  });

  final Article article;
  final Article? next;
  final VoidCallback? onNext;

  /// Pour glisser vers l'article voisin.
  final PageController? pages;

  /// Faux pour l'article voisin, déjà prêt mais pas encore sous les yeux.
  final bool affiche;

  @override
  State<ArticleView> createState() => _ArticleViewState();
}

class _ArticleViewState extends State<ArticleView> {
  final _scroll = ScrollController();
  final _progress = ValueNotifier<double>(0);
  final _tirage = ValueNotifier<double>(0);
  static const _seuilSuite = 140.0;
  bool _pretPourSuite = false;
  double _depassement = 0;
  bool _seuilAtteint = false;
  late final Memoire _memoire = context.read<Memoire>();
  late final Compteur _compteur = context.read<Compteur>();
  late Article _article = widget.article;
  String? _erreur;
  String _selection = '';

  /// Où la lecture précédente s'était arrêtée ; null une fois repris.
  double? _reprise;
  bool _repris = false;
  late final AppLifecycleListener _cycle;

  /// Le temps passé à lire, et jusqu'où : pour le compteur.
  late final Chrono _chrono;
  final _pied = GlobalKey();
  final _texte = GlobalKey();
  double? _largeur;
  late final _place = GardePlace(
    position: () => _scroll.hasClients ? _scroll.position : null,
    racine: () => _texte.currentContext?.findRenderObject(),
  );
  Duration _lisDepuis = Duration.zero;
  double _profondeur = 0;
  bool _lu = false;

  @override
  void initState() {
    super.initState();
    final horloge = context.read<Horloge>();
    _chrono = Chrono(() => horloge.maintenant);
    // Lu ici : `dispose` n'a plus le droit de chercher dans l'arbre.
    _compteur;
    _cycle = AppLifecycleListener(
      onHide: () {
        if (widget.affiche) _quitter();
      },
      onShow: () {
        if (widget.affiche && !_article.sansTexte) _chrono.partir();
      },
    );
    _scroll.addListener(() {
      final max = _scroll.position.maxScrollExtent;
      _progress.value = max <= 0 ? 0 : (_scroll.offset / max).clamp(0, 1);
      if (_place.enCours) return;
      _chrono.bouger();
      _mesurer();
    });
    final position = _memoire.lecture(_article.id)?.position ?? 0;
    if (position > 0.05 && position < 0.85) _reprise = position;
    if (_article.sansTexte) {
      _charger();
    } else {
      _presenter();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final largeur = MediaQuery.sizeOf(context).width;
    if (_largeur != null && _largeur != largeur) _place.garder();
    _largeur = largeur;
  }

  @override
  void didUpdateWidget(ArticleView avant) {
    super.didUpdateWidget(avant);
    if (widget.affiche && !avant.affiche) _presenter();
    if (!widget.affiche && avant.affiche) _quitter();
  }

  /// L'article n'est plus sous les yeux.
  void _quitter() {
    _retenir();
    if (!_chrono.tourne) return;
    _chrono.arreter();
    _mesurer();
    final temps = _chrono.total;
    if (_compteur.tempsDeLecture(_article, temps, _profondeur)) {
      _lisDepuis += _chrono.prendre();
    }
  }

  /// Jusqu'où l'article est descendu sous les yeux. Le pied de page ne compte
  /// pas : le texte est fini quand « Fin de l'article » apparaît.
  void _mesurer() {
    if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) return;
    final p = _scroll.position;
    final pied = _pied.currentContext?.findRenderObject();
    if (pied is! RenderBox || !pied.hasSize) return;
    final vue = context.findRenderObject();
    if (vue is! RenderBox || !vue.hasSize) return;
    final haut = pied.localToGlobal(Offset.zero, ancestor: vue).dy;
    final total = p.maxScrollExtent + p.viewportDimension - pied.size.height;
    final vu = haut < vue.size.height - 40
        ? 1.0
        : math.min(0.99, (p.pixels + p.viewportDimension) / total);
    _profondeur = math.max(_profondeur, vu);
    if (_lu || _profondeur < 1) return;
    // Descendre d'un trait jusqu'en bas n'est pas lire.
    final credible = Duration(seconds: _article.readingMinutes * 15);
    if (_lisDepuis + _chrono.total < credible) return;
    _lu = true;
    _compteur.articleLu(_article);
  }

  /// Retient l'endroit où l'on s'arrête, aussi quand l'app passe à l'arrière :
  /// le téléphone peut la fermer sans prévenir.
  void _retenir() {
    if (_progress.value > 0) _memoire.arreterA(_article.id, _progress.value);
  }

  @override
  void dispose() {
    if (widget.affiche) _quitter();
    _cycle.dispose();
    _scroll.dispose();
    _progress.dispose();
    _tirage.dispose();
    super.dispose();
  }

  /// En bas d'un article, un nouveau geste volontaire vers le haut ouvre
  /// l'article suivant. Un défilement lancé plus haut s'arrête simplement en bas.
  ///
  /// On mesure le chemin du doigt, pas celui de la page : Android la retient,
  /// l'iPhone la laisse filer avec un élastique.
  bool _surDefilementSuite(ScrollNotification n) {
    if (widget.next == null || widget.onNext == null) return false;
    if (n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollStartNotification) {
      _finirTirage();
      _pretPourSuite = n.dragDetails != null && n.metrics.extentAfter <= 2.0;
      return false;
    }
    if (!_pretPourSuite) return false;
    final m = n.metrics;
    final DragUpdateDetails? doigt;
    var avance = 0.0;
    switch (n) {
      case OverscrollNotification():
        doigt = n.dragDetails;
        avance = n.overscroll;
      case ScrollUpdateNotification():
        doigt = n.dragDetails;
        if (m.pixels > m.maxScrollExtent) {
          // Moins ce que la page avait encore à parcourir jusqu'en bas.
          final reste = m.maxScrollExtent - (m.pixels - (n.scrollDelta ?? 0));
          avance = -(doigt?.primaryDelta ?? 0) - math.max(0, reste);
        } else if (m.extentAfter > 2.0) {
          avance = -_depassement;
        }
      case ScrollEndNotification():
        doigt = null;
      default:
        return false;
    }
    if (doigt != null) {
      _depassement = (_depassement + avance).clamp(0.0, _seuilSuite * 1.4);
      _actualiserTirage();
      return false;
    }
    // Le doigt est levé. Sur Android le défilement s'arrête aussitôt ; sur
    // iPhone la page revient d'abord à sa place, sans attendre la fin.
    final ouvrir = _seuilAtteint;
    _finirTirage();
    if (ouvrir) _horsMiseEnPage(() => widget.onNext?.call());
    return false;
  }

  /// La fin d'un défilement peut être annoncée pendant la mise en page : ce qui
  /// redessine attend alors la fin de l'image en cours.
  void _horsMiseEnPage(VoidCallback suite) {
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      suite();
      return;
    }
    scheduler.addPostFrameCallback((_) {
      if (mounted) suite();
    });
  }

  void _finirTirage() {
    _pretPourSuite = false;
    _depassement = 0;
    _seuilAtteint = false;
    if (_tirage.value != 0) _horsMiseEnPage(() => _tirage.value = 0);
  }

  void _actualiserTirage() {
    final p = (_depassement / _seuilSuite).clamp(0.0, 1.0);
    _tirage.value = p;
    if (p >= 1.0 && !_seuilAtteint) {
      _seuilAtteint = true;
      HapticFeedback.lightImpact();
    } else if (p < 1.0 && _seuilAtteint) {
      _seuilAtteint = false;
    }
  }

  /// Un article venu de l'index n'a que son titre : le texte arrive ici.
  Future<void> _charger() async {
    setState(() => _erreur = null);
    try {
      final a = await context.read<WpApi>().fetchPost(widget.article.id);
      if (!mounted) return;
      setState(() => _article = a);
      _presenter();
    } on ApiException catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    }
  }

  /// L'article est sous les yeux : on s'en souvient, et on reprend la lecture
  /// là où elle s'était arrêtée.
  void _presenter() {
    if (!widget.affiche || _article.sansTexte) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _memoire.ouvrir(_article);
      _compteur.article(_article);
      _chrono.partir();
      if (_reprise != null) _reprendre(4);
    });
  }

  /// La hauteur d'un long article se précise au fil de sa construction : on
  /// vise plusieurs fois de suite.
  void _reprendre(int essais) {
    final position = _reprise;
    if (position == null || !mounted || !_scroll.hasClients) return;
    _scroll.jumpTo(position * _scroll.position.maxScrollExtent);
    if (essais > 0) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _reprendre(essais - 1),
      );
      WidgetsBinding.instance.scheduleFrame();
    } else {
      setState(() {
        _reprise = null;
        _repris = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = _article;
    final pages = deuxPages(context);
    // Le journal ouvert : la photo et le titre à gauche, le texte à droite.
    // Sinon, une colonne de lecture limitée à ~680 px sur tablette.
    final side = math.max(20.0, margeLaterale(context));
    final (gauche, droite) = pages == null ? (side, side) : (0.0, 20.0);
    // Taille choisie dans l'app, en plus du réglage du téléphone.
    final scale = context.watch<Reglages>().textScale;

    return Stack(
      children: [
        MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: EchelleMultipliee(
              MediaQuery.textScalerOf(context),
              scale,
            ),
          ),
          child: SelectionArea(
            onSelectionChanged: (s) => _selection = s?.plainText ?? '',
            contextMenuBuilder: _menu,
            child: _Feuilleter(
              pages: widget.pages,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (pages != null)
                    Padding(
                      padding: EdgeInsets.only(right: pages.blanc),
                      child: SizedBox(
                        width: pages.gauche + 16,
                        child: SingleChildScrollView(
                          primary: false,
                          padding: const EdgeInsets.fromLTRB(20, 22, 0, 32),
                          child: _Affiche(article: a),
                        ),
                      ),
                    ),
                  Expanded(
                    key: const ValueKey('texte'),
                    child: Scrollbar(
                      controller: _scroll,
                      child: NotificationListener<ScrollNotification>(
                        onNotification: _surDefilementSuite,
                        child: CustomScrollView(
                          controller: _scroll,
                          slivers: [
                            SliverPadding(
                              padding: EdgeInsets.fromLTRB(
                                gauche,
                                22,
                                droite,
                                0,
                              ),
                              sliver: SliverToBoxAdapter(
                                child: pages == null
                                    ? _Header(article: a)
                                    : Text(
                                        a.excerpt,
                                        style: context.typo.chapo,
                                      ),
                              ),
                            ),
                            SliverPadding(
                              key: _texte,
                              padding: EdgeInsets.fromLTRB(
                                gauche,
                                24,
                                droite,
                                0,
                              ),
                              sliver: a.sansTexte
                                  ? SliverToBoxAdapter(child: _attente(context))
                                  : ArticleHtml(
                                      a.contentHtml,
                                      sliver: true,
                                      lexique: true,
                                    ),
                            ),
                            if (!a.sansTexte)
                              SliverPadding(
                                padding: EdgeInsets.fromLTRB(
                                  gauche,
                                  8,
                                  droite,
                                  48,
                                ),
                                sliver: SliverToBoxAdapter(
                                  child: SelectionContainer.disabled(
                                    child: _Footer(
                                      key: _pied,
                                      article: a,
                                      next: widget.next,
                                      onNext: widget.onNext,
                                      tirage: _tirage,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ValueListenableBuilder<double>(
            valueListenable: _progress,
            builder: (_, value, _) => LinearProgressIndicator(
              value: value,
              minHeight: 2,
              backgroundColor: Colors.transparent,
              color: context.encres.rouge,
            ),
          ),
        ),
        if (_repris)
          Positioned(
            left: 16,
            right: 16,
            bottom: 12,
            child: _Reprise(
              onDebut: () {
                _scroll.animateTo(
                  0,
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOut,
                );
                setState(() => _repris = false);
              },
              onFermer: () => setState(() => _repris = false),
            ),
          ),
      ],
    );
  }

  Widget _menu(BuildContext context, SelectableRegionState region) =>
      AdaptiveTextSelectionToolbar.buttonItems(
        anchors: region.contextMenuAnchors,
        buttonItems: [
          if (_selection.trim().isNotEmpty)
            ContextMenuButtonItem(
              label: 'En faire une carte',
              onPressed: () {
                region.hideToolbar();
                partagerPhrase(this.context, _article, _selection);
              },
            ),
          ...region.contextMenuButtonItems,
        ],
      );

  Widget _attente(BuildContext context) => _erreur == null
      ? const Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator()),
        )
      : CapybaraMessage(
          title: 'Pas de réseau dans la pièce ?',
          text: _erreur,
          action: 'Réessayer',
          onAction: _charger,
        );
}

/// Tourne la page quand on glisse sur le côté. La zone de sélection du texte
/// prendrait ce geste pour elle sur Android : on le saisit avant.
class _Feuilleter extends StatefulWidget {
  const _Feuilleter({required this.pages, required this.child});

  final PageController? pages;
  final Widget child;

  @override
  State<_Feuilleter> createState() => _FeuilleterState();
}

class _FeuilleterState extends State<_Feuilleter> {
  Drag? _geste;

  @override
  Widget build(BuildContext context) {
    final pages = widget.pages;
    if (pages == null) return widget.child;
    return GestureDetector(
      excludeFromSemantics: true,
      onHorizontalDragStart: (d) =>
          _geste = pages.position.drag(d, () => _geste = null),
      onHorizontalDragUpdate: (d) => _geste?.update(d),
      onHorizontalDragEnd: (d) => _geste?.end(d),
      onHorizontalDragCancel: () => _geste?.cancel(),
      child: widget.child,
    );
  }
}

/// « On reprend où vous en étiez », quelques secondes en bas de l'article.
class _Reprise extends StatefulWidget {
  const _Reprise({required this.onDebut, required this.onFermer});

  final VoidCallback onDebut;
  final VoidCallback onFermer;

  @override
  State<_Reprise> createState() => _RepriseState();
}

class _RepriseState extends State<_Reprise> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 6), widget.onFermer);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
    color: context.encres.plein,
    borderRadius: BorderRadius.circular(10),
    child: Padding(
      padding: const EdgeInsets.only(left: 16),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'On reprend où vous en étiez.',
              style: context.typo.note.copyWith(color: context.encres.surPlein),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: context.encres.surPlein,
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            onPressed: widget.onDebut,
            child: const Text('Au début'),
          ),
        ],
      ),
    ),
  );
}

/// Le haut d'un article, sur une seule colonne.
class _Header extends StatelessWidget {
  const _Header({required this.article});

  final Article article;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Titre(article),
      const Filet(margin: 16),
      if (article.excerpt.isNotEmpty) ...[
        Text(article.excerpt, style: context.typo.chapo),
        const SizedBox(height: 18),
      ],
      _BoutonEcouter(article),
      if (article.imageUrl != null) ...[
        const SizedBox(height: 22),
        _Photo(article),
      ],
    ],
  );
}

/// La page de gauche du journal ouvert : la photo, le titre, et l'écoute. Le
/// chapô est en tête du texte, en face.
class _Affiche extends StatelessWidget {
  const _Affiche({required this.article});

  final Article article;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (article.imageUrl != null) ...[
        _Photo(article),
        const SizedBox(height: 18),
      ],
      _Titre(article),
      const SizedBox(height: 18),
      _BoutonEcouter(article),
    ],
  );
}

class _Titre extends StatelessWidget {
  const _Titre(this.article);

  final Article article;

  @override
  Widget build(BuildContext context) {
    final a = article;
    final kicker = context.typo.etiquette.copyWith(color: context.encres.rouge);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text.rich(
          TextSpan(
            style: kicker,
            children: [
              if (a.mark.isNotEmpty) TextSpan(text: '${a.mark}  '),
              TextSpan(text: (a.rubrique ?? AppConfig.appName).toUpperCase()),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${kickerDate(a.date)}  ·  ≈ ${a.readingMinutes} MIN DE LECTURE',
          style: context.typo.etiquette.copyWith(
            color: context.encres.encrePale,
            fontSize: 12.5,
          ),
        ),
        const SizedBox(height: 14),
        Text(a.title, style: context.typo.titreArticle),
      ],
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo(this.article);

  final Article article;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ArticleImage(url: article.imageUrl, semanticLabel: article.imageAlt),
      if (article.imageCredit.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(article.imageCredit, style: context.typo.credit),
        ),
    ],
  );
}

class _BoutonEcouter extends StatelessWidget {
  const _BoutonEcouter(this.article);

  final Article article;

  @override
  Widget build(BuildContext context) {
    final ecoute = context.watch<EcouteController>();
    final lit = ecoute.lit(article.id);
    final (icone, texte) = switch (ecoute.etat) {
      _ when !lit => (Icons.play_arrow_rounded, 'ÉCOUTER L’ARTICLE'),
      EtatEcoute.lecture => (Icons.pause_rounded, 'METTRE EN PAUSE'),
      EtatEcoute.prepare => (Icons.hourglass_top_rounded, 'LA VOIX ARRIVE…'),
      _ => (Icons.play_arrow_rounded, 'REPRENDRE'),
    };
    return Align(
      alignment: Alignment.centerLeft,
      child: SelectionContainer.disabled(
        child: OutlinedButton.icon(
          style: journalButtonStyle(context),
          onPressed: article.sansTexte ? null : () => ecoute.basculer(article),
          icon: Icon(icone, size: 18),
          label: Text(texte),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    super.key,
    required this.article,
    this.next,
    this.onNext,
    required this.tirage,
  });

  final Article article;
  final Article? next;
  final VoidCallback? onNext;
  final ValueNotifier<double> tirage;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Filet(color: context.encres.encre, margin: 20),
        Text(
          'Fin de l’article. Bonne fin de pause\u00a0!',
          textAlign: TextAlign.center,
          style: context.typo.chapo.copyWith(fontSize: 18),
        ),
        const SizedBox(height: 16),
        _FaireLire(article: article),
        _Prolonger(article: article, exclureId: next?.id),
        _InsertDossier(article: article),
        const Etiquette(label: 'Écrire au capybara'),
        CourrierDuCapybara(article: article),
        const SizedBox(height: 6),
        Text(
          'Une phrase vous a plu\u00a0? Restez appuyé dessus, puis «\u00a0En faire une '
          'carte\u00a0».',
          style: context.typo.note,
        ),
        const SizedBox(height: 22),
        _NewsletterCard(articleLink: article.link),
        const SizedBox(height: 10),
        Center(
          child: TextButton(
            onPressed: () => ouvrirDehors(Uri.parse(article.link)),
            style: TextButton.styleFrom(
              foregroundColor: context.encres.encrePale,
            ),
            child: Text(
              'LIRE SUR LEBIENHEUREUX.BE ›',
              style: context.typo.etiquette.copyWith(
                fontSize: 12,
                color: context.encres.encrePale,
              ),
            ),
          ),
        ),
        if (next != null) ...[
          const SizedBox(height: 8),
          _CarteSuivant(article: next!, onTap: onNext, tirage: tirage),
        ],
      ],
    );
  }
}

/// Faire lire l'article à quelqu'un : l'envoyer, ou dicter son adresse courte.
class _FaireLire extends StatelessWidget {
  const _FaireLire({required this.article});

  final Article article;

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    final typo = context.typo;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: e.papierCreux,
        border: Border.all(color: e.filet),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Faire lire cet article', style: typo.titreCarte),
          const SizedBox(height: 10),
          Builder(
            builder: (context) => OutlinedButton.icon(
              style: journalButtonStyle(context),
              onPressed: () => envoyerArticle(context, article),
              icon: const Icon(Icons.ios_share, size: 18),
              label: const Text('ENVOYER L’ARTICLE'),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Au téléphone ou sur un bout de papier, son adresse courte '
            'suffit\u00a0:',
            style: typo.note,
          ),
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                adresseCourte(article),
                style: typo.titreCarte.copyWith(fontSize: 26, color: e.rouge),
              ),
              BoutonCopier(
                texte: lienCourt(article),
                etiquette: 'Copier l’adresse courte',
                message: 'Adresse copiée.',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Carte « Article suivant » en bas de lecture : s'anime quand on tire vers le
/// haut en fin d'article pour passer au suivant.
class _CarteSuivant extends StatelessWidget {
  const _CarteSuivant({
    required this.article,
    required this.onTap,
    required this.tirage,
  });

  final Article article;
  final VoidCallback? onTap;
  final ValueNotifier<double> tirage;

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    final typo = context.typo;
    return ValueListenableBuilder<double>(
      valueListenable: tirage,
      builder: (context, p, _) {
        final pret = p >= 1.0;
        final enCours = p > 0;
        final indication = pret
            ? 'Relâchez pour lire l’article suivant'
            : enCours
            ? 'Continuez de tirer pour ouvrir…'
            : 'Tirez vers le haut ou glissez vers la gauche';
        return Touche(
          onTap: onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: e.papierCreux,
              border: Border.all(color: pret ? e.rouge : e.filet),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Toujours là, pour que la page ne bouge pas sous le doigt.
                LinearProgressIndicator(
                  value: p,
                  minHeight: 3,
                  backgroundColor: enCours ? e.filet : e.papierCreux,
                  color: e.rouge,
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: AvecVignette(
                    article: article,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ARTICLE SUIVANT ›',
                          style: typo.etiquette.copyWith(
                            fontSize: 12,
                            color: e.rouge,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(article.title, style: typo.titreCarte),
                        const SizedBox(height: 4),
                        Text(
                          indication,
                          style: pret
                              ? typo.signe.copyWith(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                )
                              : typo.credit,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// « Pour prolonger cette lecture » : jusqu'à trois articles reliés, avec leur
/// photo et la raison de la suggestion. Ils sont pris parmi ceux que l'appareil
/// a déjà : rien n'est demandé au site, qui saurait sinon ce qu'on vient de lire.
class _Prolonger extends StatelessWidget {
  const _Prolonger({required this.article, this.exclureId});

  final Article article;
  final int? exclureId;

  List<Article> _connus(BuildContext context) {
    final feed = Provider.of<FeedController?>(context, listen: false);
    final journal = Provider.of<JournalController?>(context, listen: false);
    return [
      ...?feed?.articles,
      if (journal != null)
        for (final slug in AppConfig.homeSections) ...journal.section(slug),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final dossiers = context.watch<DossiersController>();
    final memoire = context.watch<Memoire>();
    final dossier = dossiers.pour(article);
    final suggestions = choisirProlongements(
      article: article,
      connus: _connus(context),
      ouverts: memoire.ouverts,
      dossierId: dossier?.id,
      exclus: {?exclureId},
    );
    if (suggestions.isEmpty) return const SizedBox.shrink();
    final liste = [for (final s in suggestions) s.article];
    final grand = MediaQuery.textScalerOf(context).scale(10) > 12;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Etiquette(label: 'Pour prolonger cette lecture'),
        for (final (i, s) in suggestions.indexed) ...[
          if (i > 0) const Filet(margin: 12),
          _CarteProlonger(suggestion: s, liste: liste, grand: grand),
        ],
      ],
    );
  }
}

class _CarteProlonger extends StatelessWidget {
  const _CarteProlonger({
    required this.suggestion,
    required this.liste,
    required this.grand,
  });

  final Suggestion suggestion;
  final List<Article> liste;
  final bool grand;

  @override
  Widget build(BuildContext context) {
    final a = suggestion.article;
    final url = grand ? a.imageUrl ?? a.thumbUrl : a.thumbUrl ?? a.imageUrl;
    final texte = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          suggestion.raison.libelle.toUpperCase(),
          style: context.typo.signe.copyWith(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 3),
        Text(a.title, style: context.typo.titreCarte.copyWith(fontSize: 18)),
      ],
    );
    return Touche(
      onTap: () => openArticle(context, liste, a),
      child: url == null
          ? texte
          : grand
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ArticleImage(url: url, semanticLabel: a.imageAlt),
                const SizedBox(height: 8),
                texte,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 96,
                  child: ArticleImage(url: url, semanticLabel: a.imageAlt),
                ),
                const SizedBox(width: 12),
                Expanded(child: texte),
              ],
            ),
    );
  }
}

/// L'article appartient à un dossier : où en est-on, et comment le suivre.
class _InsertDossier extends StatelessWidget {
  const _InsertDossier({required this.article});

  final Article article;

  @override
  Widget build(BuildContext context) {
    final d = context.watch<DossiersController>().pour(article);
    if (d == null) return const SizedBox.shrink();
    final fait = d.etat.faits.firstOrNull ?? d.etat.intro;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Encart(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('LE DOSSIER', style: context.typo.signe),
            const SizedBox(height: 3),
            Text(d.nom, style: context.typo.titreCarte),
            if (fait.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                fait,
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
                style: context.typo.resume,
              ),
            ],
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      onPressed: () => ouvrirDossier(context, d.id),
                      child: const Text('Voir la chronologie ›'),
                    ),
                  ),
                ),
                BoutonSuivre(dossier: d),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

void tailleDuTexte(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  sheetAnimationStyle: animationJournal(context),
  builder: (_) => const _TextSizeSheet(),
);

class _TextSizeSheet extends StatelessWidget {
  const _TextSizeSheet();

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<Reglages>();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Etiquette(label: 'Taille du texte'),
            Row(
              children: [
                for (final s in Reglages.scales)
                  Expanded(
                    child: Touche(
                      choisie: prefs.textScale == s,
                      etiquette: 'Texte à ${(s * 100).round()} %',
                      onTap: () {
                        HapticFeedback.selectionClick();
                        prefs.setTextScale(s);
                      },
                      child: Container(
                        height: 64,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: prefs.textScale == s
                                ? context.encres.rouge
                                : context.encres.filet,
                          ),
                        ),
                        child: Text(
                          'Aa',
                          textScaler: TextScaler.noScaling,
                          style: context.typo.corps.copyWith(
                            fontSize: 18 * s,
                            color: prefs.textScale == s
                                ? context.encres.rouge
                                : context.encres.encre,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// La newsletter du matin. Toujours présentée comme gratuite, jamais comme
/// un « abonnement », pour qu'on ne la confonde pas avec un service payant.
class _NewsletterCard extends StatelessWidget {
  const _NewsletterCard({required this.articleLink});

  final String articleLink;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: context.encres.encre),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'NEWSLETTER GRATUITE',
            style: context.typo.etiquette.copyWith(
              fontSize: 12,
              color: context.encres.rouge,
            ),
          ),
          const SizedBox(height: 4),
          Text('☀️ Le Réveil du Bien Heureux', style: context.typo.titreCarte),
          const SizedBox(height: 6),
          Text(
            'Chaque matin à 7 h, les nouveaux articles dans votre boîte mail. '
            'Gratuit, désinscription quand vous voulez.',
            style: context.typo.resume,
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            style: journalButtonStyle(context),
            onPressed: () => ouvrirDehors(
              Uri.parse('$articleLink${AppConfig.newsletterAnchor}'),
            ),
            child: const Text('M’INSCRIRE GRATUITEMENT'),
          ),
        ],
      ),
    );
  }
}
