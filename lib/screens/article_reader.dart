import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show Drag, DragStartBehavior;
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
import '../models/feuille.dart';
import '../widgets/coin_corne.dart';
import '../widgets/mise_en_page.dart';
import '../widgets/tiles.dart';
import 'dossier_screen.dart';
import 'la_der.dart';
import 'dossiers_view.dart';
import '../widgets/touche.dart';
import '../widgets/tranche.dart';

/// Lecture d'articles : on glisse latéralement vers l'article suivant ou
/// précédent de la liste d'où l'on vient.
class ArticleReader extends StatefulWidget {
  const ArticleReader({
    super.key,
    required this.articles,
    this.initialIndex = 0,
    this.feuille = Feuille.liste,
  });

  final List<Article> articles;
  final int initialIndex;
  final Feuille feuille;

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
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  bool _der = false;
  late final List<Article> _numero;

  @override
  void initState() {
    super.initState();
    // Figer aussi les autres titres, avant la première page lue.
    final articles = widget.feuille == Feuille.numero
        ? widget.articles
        : context.read<FeedController>().articles;
    final date = widget.feuille == Feuille.pause
        ? context.read<Horloge>().maintenant
        : widget.articles.first.date.toLocal();
    _numero = [
      for (final a in articles)
        if (DateUtils.isSameDay(a.date.toLocal(), date)) a,
    ];
  }

  Future<void> _terminer() async {
    if (_der || !mounted || ModalRoute.of(context)?.isCurrent != true) return;
    setState(() => _der = true);
    await Navigator.push(
      context,
      PageRouteBuilder<void>(
        transitionDuration: tempsDuPli(context),
        reverseTransitionDuration: tempsDuPli(context),
        pageBuilder: (_, _, _) => LaDer(numero: _numero, lien: _current.link),
        transitionsBuilder: (_, animation, _, page) =>
            FadeTransition(opacity: animation, child: page),
      ),
    );
    if (mounted) setState(() => _der = false);
  }

  Future<void> _feuilleter() async {
    final page = await showModalBottomSheet<int>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      sheetAnimationStyle: animationJournal(context),
      builder: (_) => Tranche(articles: widget.articles, page: _index),
    );
    if (mounted && page != null && page != _index) _goTo(page);
  }

  void _goTo(int index) {
    if (MediaQuery.disableAnimationsOf(context) || (index - _index).abs() > 1) {
      _pages.jumpToPage(index);
      return;
    }
    _pages.animateToPage(
      index,
      duration: tempsDuPli(context),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final favorites = context.watch<FavoritesController>();
    final saved = favorites.contains(_current.id);
    final cote = colonneDuSysteme(context);
    final confort = context.select<Reglages, bool>((r) => r.grandConfort);
    final isole = widget.feuille == Feuille.lien;
    final folio = isole
        ? 'Journal'
        : '${_index + 1} sur ${widget.articles.length}';
    final libelle = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        folio,
        style: context.typo.bouton.copyWith(color: context.encres.titre),
      ),
    );
    final numero = isole
        ? libelle
        : Touche(
            etiquette: '$folio, feuilleter le numéro',
            onTap: _feuilleter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: confort ? 56 : 48,
                minWidth: confort ? 56 : 48,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [libelle, const Icon(Icons.expand_more, size: 20)],
                ),
              ),
            ),
          );
    final commandes = [
      IconButton(
        tooltip: 'Taille du texte',
        icon: Text(
          'Aa',
          textScaler: TextScaler.noScaling,
          style: context.typo.titreCarte.copyWith(fontSize: 23),
        ),
        onPressed: () => tailleDuTexte(context),
      ),
      _BoutonEcouter(_current),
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
      IconButton(
        tooltip: 'Cet article',
        icon: const Icon(Icons.more_horiz),
        onPressed: () => _menuArticle(
          context,
          _current,
          _index + 1 < widget.articles.length
              ? widget.articles[_index + 1]
              : null,
        ),
      ),
    ];
    final commandesLarges = confort && MediaQuery.sizeOf(context).width < 400;
    final barre = Row(
      children: [
        const BackButton(),
        Expanded(
          child: Align(alignment: Alignment.centerLeft, child: numero),
        ),
        if (!commandesLarges) ...commandes,
      ],
    );
    return Scaffold(
      appBar: cote != null
          ? null
          : PreferredSize(
              preferredSize: Size.fromHeight(commandesLarges ? 112 : 56),
              child: SafeArea(
                bottom: false,
                child: IconButtonTheme(
                  data: IconButtonThemeData(
                    style: IconButton.styleFrom(
                      minimumSize: Size.square(confort ? 56 : 48),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      barre,
                      if (commandesLarges)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: commandes,
                        ),
                    ],
                  ),
                ),
              ),
            ),
      body: Cadre(
        cote: cote,
        colonne: cote == null
            ? null
            : ColonneCommandes(
                cote: cote,
                haut: [const BackButton(), numero],
                bas: commandes,
              ),
        child: PageView.builder(
          controller: _pages,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: widget.articles.length,
          onPageChanged: (i) => setState(() => _index = i),
          itemBuilder: (context, i) => ArticleView(
            key: ValueKey(widget.articles[i].id),
            article: widget.articles[i],
            next: i + 1 < widget.articles.length
                ? widget.articles[i + 1]
                : null,
            pageSuivante: '${i + 2} SUR ${widget.articles.length}',
            onNext: i + 1 < widget.articles.length
                ? () => _goTo(i + 1)
                : widget.feuille.aUneDer
                ? _terminer
                : null,
            pages: _pages,
            affiche: !_der && i == _index,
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
    this.pageSuivante = '',
    this.onNext,
    this.pages,
    this.affiche = true,
  });

  final Article article;
  final Article? next;
  final String pageSuivante;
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
  (double, double, double)? _forme;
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
    if (_article.sansTexte && widget.affiche) {
      _charger();
    } else {
      _presenter();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final forme = (
      MediaQuery.sizeOf(context).width,
      MediaQuery.textScalerOf(context).scale(16),
      Provider.of<Reglages>(context).textScale,
    );
    if (_forme != null && _forme != forme) _place.garder();
    _forme = forme;
  }

  @override
  void didUpdateWidget(ArticleView avant) {
    super.didUpdateWidget(avant);
    if (widget.affiche && !avant.affiche) {
      if (_article.sansTexte) {
        _charger();
      } else {
        _presenter();
      }
    }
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
    if (!widget.affiche || widget.onNext == null) return false;
    if (n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollStartNotification) {
      _finirTirage();
      _pretPourSuite =
          n.dragDetails != null &&
          n.dragDetails!.globalPosition.dx >= 24 &&
          n.metrics.extentAfter <= 2.0;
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
      if (!mounted || !widget.affiche) return;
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
    final side = math.max(22.0, margeLaterale(context));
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
              terminer: widget.next == null ? widget.onNext : null,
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
                          child: _Entete(a, ouvert: true),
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
                          dragStartBehavior: DragStartBehavior.down,
                          physics: const AlwaysScrollableScrollPhysics(),
                          controller: _scroll,
                          slivers: [
                            SliverPadding(
                              padding: pages == null
                                  ? EdgeInsets.zero
                                  : EdgeInsets.only(top: 22, right: droite),
                              sliver: SliverToBoxAdapter(
                                child: pages == null
                                    ? _Entete(a, marge: side)
                                    : _Chapo(a),
                              ),
                            ),
                            SliverPadding(
                              key: _texte,
                              padding: EdgeInsets.fromLTRB(
                                gauche,
                                14,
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
                                      pageSuivante: widget.pageSuivante,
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
                if (MediaQuery.disableAnimationsOf(context)) {
                  _scroll.jumpTo(0);
                } else {
                  _scroll.animateTo(
                    0,
                    duration: tempsDuPli(context),
                    curve: Curves.easeOut,
                  );
                }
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
  const _Feuilleter({required this.pages, required this.child, this.terminer});
  final VoidCallback? terminer;

  final PageController? pages;
  final Widget child;

  @override
  State<_Feuilleter> createState() => _FeuilleterState();
}

class _FeuilleterState extends State<_Feuilleter> {
  Drag? _geste;
  double? _depart;

  @override
  Widget build(BuildContext context) {
    final pages = widget.pages;
    if (pages == null) return widget.child;
    return GestureDetector(
      excludeFromSemantics: true,
      dragStartBehavior: DragStartBehavior.down,
      onHorizontalDragStart: (d) {
        _depart = d.globalPosition.dx >= 24 ? d.globalPosition.dx : null;
        if (_depart != null) {
          _geste = pages.position.drag(d, () => _geste = null);
        }
      },
      onHorizontalDragUpdate: (d) => _geste?.update(d),
      onHorizontalDragEnd: (d) {
        final debut = _depart;
        _geste?.end(d);
        _geste = null;
        _depart = null;
        if (debut != null && debut - d.globalPosition.dx >= 72) {
          widget.terminer?.call();
        }
      },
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
class _Entete extends StatelessWidget {
  const _Entete(this.article, {this.marge = 0, this.ouvert = false});
  final Article article;
  final double marge;
  final bool ouvert;

  @override
  Widget build(BuildContext context) {
    final a = article;
    final photo = a.imageUrl ?? a.thumbUrl;
    final t = context.typo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SelectionContainer.disabled(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: marge),
            child: TitreCourant(a.date),
          ),
        ),
        CoinCorne(
          id: a.id,
          taille: 42,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (photo != null)
                ArticleImage(
                  url: photo,
                  semanticLabel: a.imageAlt,
                  format: 2.03,
                  secours: a.thumbUrl,
                ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: marge),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (photo != null && a.imageCredit.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          a.imageCredit,
                          style: t.credit.copyWith(fontSize: 11.2),
                        ),
                      ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        Text(
                          (a.rubrique ?? AppConfig.appName).toUpperCase(),
                          style: t.rubrique,
                        ),
                        Text(
                          '·  ${heure(a.date).toUpperCase()}  ·  ${a.readingMinutes} MIN',
                          style: t.rubrique,
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Text(
                      a.title,
                      style: t.titreArticle.copyWith(
                        fontSize: 32,
                        height: 1.04,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (!ouvert && a.excerpt.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      _Chapo(a),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Chapo extends StatelessWidget {
  const _Chapo(this.article);
  final Article article;
  @override
  Widget build(BuildContext context) => Text(
    article.excerpt,
    style: context.typo.chapo.copyWith(
      fontFamily: Fonts.titre,
      fontStyle: FontStyle.italic,
      fontWeight: FontWeight.normal,
      fontSize: 19,
      height: 1.3,
      color: context.encres.encreDoux,
    ),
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
      _ when !lit => (Icons.headphones_outlined, 'Écouter l’article'),
      EtatEcoute.lecture => (Icons.pause_rounded, 'Mettre en pause'),
      EtatEcoute.prepare => (Icons.hourglass_top_rounded, 'La voix arrive…'),
      _ => (Icons.play_arrow_rounded, 'Reprendre'),
    };
    return IconButton(
      tooltip: texte,
      icon: Icon(icone),
      onPressed: article.sansTexte ? null : () => ecoute.basculer(article),
    );
  }
}

void _menuArticle(BuildContext context, Article article, Article? next) {
  showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    sheetAnimationStyle: animationJournal(context),
    builder: (feuille) => FractionallySizedBox(
      heightFactor: .88,
      child: SafeArea(
        child: Cadre(
          child: DoublePage(
            nom: 'options-${article.id}',
            haut: 12,
            debut: [
              Row(
                children: [
                  Expanded(
                    child: Text('Cet article', style: context.typo.titreUne),
                  ),
                  IconButton(
                    tooltip: 'Fermer',
                    onPressed: () => Navigator.pop(feuille),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Text(
                '${kickerDate(article.date)}  ·  ≈ ${article.readingMinutes} MIN DE LECTURE',
                style: context.typo.rubrique,
              ),
              Builder(
                builder: (c) => ListTile(
                  leading: const Icon(Icons.ios_share),
                  title: const Text('Partager'),
                  onTap: () {
                    envoyerArticle(c, article);
                    Navigator.pop(feuille);
                  },
                ),
              ),
              _Prolonger(article: article, exclureId: next?.id),
              _InsertDossier(article: article),
            ],
            suite: [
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
            ],
          ),
        ),
      ),
    ),
  );
}

class _Footer extends StatelessWidget {
  const _Footer({
    super.key,
    required this.article,
    this.next,
    this.onNext,
    required this.tirage,
    required this.pageSuivante,
  });
  final Article article;
  final Article? next;
  final VoidCallback? onNext;
  final ValueNotifier<double> tirage;
  final String pageSuivante;

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Center(
          child: Transform.rotate(
            angle: math.pi / 4,
            child: ColoredBox(
              color: e.rouge,
              child: const SizedBox.square(dimension: 9),
            ),
          ),
        ),
        const SizedBox(height: 17),
        Text('Son adresse courte', style: context.typo.note),
        Wrap(
          spacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              adresseCourte(article),
              style: context.typo.titreCarte.copyWith(
                fontSize: 32,
                height: 1.1,
              ),
            ),
            BoutonCopier(
              texte: lienCourt(article),
              etiquette: 'Copier l’adresse courte',
              message: 'Adresse copiée.',
            ),
          ],
        ),
        const SizedBox(height: 10),
        Builder(
          builder: (context) => OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: e.titre),
              foregroundColor: e.titre,
            ),
            onPressed: () => envoyerArticle(context, article),
            icon: const Icon(Icons.ios_share, size: 20),
            label: const Text('Envoyer l’article'),
          ),
        ),
        if (onNext != null) ...[
          const SizedBox(height: 28),
          ValueListenableBuilder<double>(
            valueListenable: tirage,
            builder: (context, p, _) {
              final suivant = next;
              return Touche(
                onTap: onNext,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LinearProgressIndicator(
                      value: p,
                      minHeight: 2,
                      backgroundColor: e.titre,
                      color: e.rouge,
                    ),
                    const SizedBox(height: 14),
                    if (suivant == null)
                      Text(
                        'Terminer',
                        style: context.typo.titreCarte.copyWith(color: e.rouge),
                      )
                    else
                      CoinCorne(
                        id: suivant.id,
                        child: AvecVignette(
                          article: suivant,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'PAGE SUIVANTE · $pageSuivante →',
                                style: context.typo.rubrique,
                              ),
                              const SizedBox(height: 7),
                              Text(
                                suivant.title,
                                style: context.typo.titreCarte.copyWith(
                                  height: 1.08,
                                  fontSize: 23,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      p >= 1
                          ? (suivant == null
                                ? 'Relâchez pour terminer'
                                : 'Relâchez pour lire l’article suivant')
                          : 'Tirez vers le haut ou glissez vers la gauche',
                      style: context.typo.credit,
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ],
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
