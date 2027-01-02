import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../ecoute/ecoute_controller.dart';
import '../services/compteur.dart';
import '../services/liens.dart';
import '../services/local_store.dart';
import '../services/portier.dart';
import '../services/wp_api.dart';
import '../state/dossiers_controller.dart';
import '../state/feed_controller.dart';
import '../state/journal_controller.dart';
import '../state/pause_controller.dart';
import '../state/reglages.dart';
import '../widgets/barre_ecoute.dart';
import '../widgets/barre_onglets.dart';
import '../widgets/ecran.dart';
import '../state/retour_au_journal.dart';
import '../widgets/manchette.dart';
import '../widgets/mise_en_page.dart';
import '../widgets/nav_strip.dart';
import '../theme.dart';
import 'article_reader.dart';
import 'couverture.dart';
import 'favorites_screen.dart';
import 'numeros_screen.dart';
import '../models/pli.dart';
import 'a_faire_view.dart';
import 'dossier_screen.dart';
import 'dossiers_view.dart';
import 'ecouter_view.dart';
import 'journal_drawer.dart';
import 'labo_screen.dart';
import 'pause_view.dart';
import 'rubrique_view.dart';
import 'search_screen.dart';
import 'secours_view.dart';
import 'une_view.dart';

const _pause = 'pause';
const _journal = 'journal';
const _dossiers = 'dossiers';
const _aFaire = 'a-faire';
const _secours = 'secours';
const _ecouter = 'ecouter';

const List<Onglet> _onglets = [
  (
    cle: _journal,
    nom: 'Journal',
    icone: Icons.newspaper_outlined,
    choisi: Icons.newspaper,
  ),
  (
    cle: _dossiers,
    nom: 'Dossiers',
    icone: Icons.folder_outlined,
    choisi: Icons.folder,
  ),
  (
    cle: _aFaire,
    nom: 'À faire',
    icone: Icons.check_box_outlined,
    choisi: Icons.check_box,
  ),
  _ongletSecours,
];

/// Le grand confort n'a que trois entrées, l'écoute d'abord. Le reste est dans
/// le menu.
const List<Onglet> _ongletsConfort = [
  (
    cle: _ecouter,
    nom: 'Écouter',
    icone: Icons.volume_up_outlined,
    choisi: Icons.volume_up,
  ),
  (
    cle: _pause,
    nom: 'Lire',
    icone: Icons.menu_book_outlined,
    choisi: Icons.menu_book,
  ),
  _ongletSecours,
];

const Onglet _ongletSecours = (
  cle: _secours,
  nom: 'Secours',
  icone: Icons.support_outlined,
  choisi: Icons.support,
);

/// La une, les autres onglets et le journal complet.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _une = 'une';
  static const _couverture = 'couverture';
  static const _titres = 'titres';

  final _scaffold = GlobalKey<ScaffoldState>();
  final _feeds = <String, FeedController>{};
  late final Portier _portier;
  late final RetourAuJournal _retour;

  /// Null = le premier onglet de la présentation choisie.
  String? _onglet;

  /// Dans « Le Journal » : la une ou une rubrique.
  String _page = _couverture;

  /// Le pli ouvert, tel qu'on l'a soulevé : il ne bouge plus pendant qu'on lit.
  (Pli, ChoixPli)? _pli;

  /// Dernier écran compté.
  String? _compte;

  @override
  void initState() {
    super.initState();
    _retour = context.read<RetourAuJournal>()..addListener(_refermer);
    _portier = Portier(context.read(), _entrer);
    _compter();
  }

  @override
  void dispose() {
    _retour.removeListener(_refermer);
    _portier.fermer();
    for (final f in _feeds.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _refermer() => _montrer(_confort ? _pause : _journal, _couverture);

  // ---- Entrées

  void _entrer(Entree entree) {
    if (!mounted) return;
    context.read<Compteur>().arrivee(switch (entree) {
      EntreeLien(:final par) => par,
      _ => 'partage',
    });
    Navigator.of(context).popUntil((r) => r.isFirst);
    switch (entree) {
      case EntreeTexte(:final texte, :final loupe):
        final outil = loupe ? OutilLabo.loupe : OutilLabo.lien;
        ouvrirLabo(context, outil, texte: texte);
      case EntreeImage(:final chemin, :final loupe):
        final outil = loupe ? OutilLabo.loupe : OutilLabo.photo;
        ouvrirLabo(context, outil, image: chemin);
      case EntreeLien(:final uri) when uri.scheme == 'lebienheureux':
        _suivre(uri);
      case EntreeLien(:final uri):
        ouvrirLien(context, uri.toString());
    }
  }

  /// `lebienheureux://article/4625`, `lebienheureux://pause`…
  void _suivre(Uri uri) {
    final id = int.tryParse(uri.pathSegments.firstOrNull ?? '');
    switch (uri.host) {
      case 'article' when id != null:
        final journal = context.read<JournalController>();
        ouvrirArticleParId(
          context,
          id,
          connus: [
            context.read<FeedController>().articles,
            for (final slug in AppConfig.homeSections) journal.section(slug),
          ],
        );
      case 'journal':
        _toutLeJournal('notification');
      case 'dossier':
        _aller(_dossiers);
        if (id != null) ouvrirDossier(context, id);
      case 'pause':
        _aller(_pause);
      case _aFaire:
        _aller(_aFaire);
      case _secours:
        _aller(_secours);
      case _ecouter:
        final pause = context.read<PauseController>().pause;
        if (pause != null) {
          context.read<EcouteController>().ecouter(pause.articles);
        }
      case 'labo':
        ouvrirLabo(context, OutilLabo.lien);
    }
  }

  // ---- Navigation

  bool get _confort => context.read<Reglages>().grandConfort;

  /// Sans [page], « Le Journal » rouvre là où on l'avait laissé.
  void _montrer(String? onglet, [String? page]) {
    setState(() {
      _onglet = onglet;
      _page = page ?? _page;
    });
    _compter();
  }

  /// L'écran affiché, compté une fois tant qu'on y reste.
  void _compter() {
    final onglets = _confort ? _ongletsConfort : _onglets;
    final onglet = _onglet ?? onglets.first.cle;
    // Le choix de durée reste sur l'écran d'accueil historique.
    final ecran = onglet == _journal
        ? (_page == _couverture || _page == _titres ? _pause : _page)
        : onglet;
    if (ecran == _compte) return;
    _compte = ecran;
    context.read<Compteur>().ecran(ecran);
  }

  /// Un onglet absent du grand confort s'ouvre comme une page.
  void _aller(String cle) {
    if (cle == _pause) {
      _montrer(_confort ? _pause : _journal, _pause);
      return;
    }
    final presents = _confort ? _ongletsConfort : _onglets;
    if (presents.any((o) => o.cle == cle)) {
      _montrer(cle);
      return;
    }
    context.read<Compteur>().ecran(cle);
    _pousser(
      cle == _dossiers ? 'Dossiers' : 'À faire',
      cle == _dossiers ? const DossiersView() : const AFaireView(),
    );
  }

  void _pousser(String titre, Widget corps) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Ecran(titre: titre, journal: true, corps: corps),
    ),
  );

  void _ouvrirRubrique(String slug) {
    if (slug == DossiersController.slugRacine) return _aller(_dossiers);
    if (!_confort && AppConfig.navRubriques.contains(slug)) {
      _montrer(_journal, slug);
      return;
    }
    final category = context.read<JournalController>().bySlug(slug);
    if (category == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            RubriqueScreen(title: category.name, categoryId: category.id),
      ),
    );
  }

  void _toutLeJournal(String depuis) {
    context.read<Compteur>().toutLeJournal(depuis);
    if (_confort) {
      _pousser('Tout le journal', UneView(onRubrique: _ouvrirRubrique));
    } else {
      _montrer(_journal, _une);
    }
  }

  Future<void> _rafraichir() => Future.wait([
    context.read<FeedController>().refresh(),
    context.read<JournalController>().refresh(),
  ]);

  /// Les rubriques déjà ouvertes restent en mémoire : y revenir est instantané.
  FeedController _feedFor(int categoryId) => _feeds.putIfAbsent(
    '$categoryId',
    () => FeedController(
      context.read<WpApi>(),
      context.read<LocalStore>(),
      categoryId: categoryId,
      cacheKey: 'cat:$categoryId',
    )..start(),
  );

  @override
  Widget build(BuildContext context) {
    final confort = context.select<Reglages, bool>((r) => r.grandConfort);
    final onglets = confort ? _ongletsConfort : _onglets;
    final onglet = onglets.any((o) => o.cle == _onglet)
        ? _onglet!
        : onglets.first.cle;
    final lire = onglet == _journal || onglet == _pause;
    final couverture = lire && _page == _couverture;
    final titres = lire && _page == _titres && _pli != null;
    final accueil =
        onglet == onglets.first.cle && ((confort && !titres) || couverture);
    void menu() => _scaffold.currentState?.openDrawer();
    void chercher() => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const SearchScreen()));

    final cote = coteDesOnglets(context);
    final barre = BarreOnglets(
      onglets: onglets,
      choisi: onglet,
      grands: confort,
      cote: cote,
      onChoix: (cle) {
        // D'un autre onglet, on retrouve sa page. Retoucher « Journal »
        // ramène toujours à la couverture.
        _montrer(cle, cle == onglet && lire ? _couverture : null);
      },
    );

    return PopScope(
      canPop: accueil,
      onPopInvokedWithResult: (parti, _) {
        if (parti) return;
        _montrer(null, _couverture);
      },
      child: Scaffold(
        key: _scaffold,
        // Le bord gauche de l'iPhone sert à revenir, sauf là où s'ouvre l'app.
        drawerEnableOpenDragGesture:
            !(lire && !couverture && _BordRetour.actif(context)),
        drawer: JournalDrawer(
          onRubrique: _ouvrirRubrique,
          onAFaire: confort ? () => _aller(_aFaire) : null,
        ),
        appBar: couverture
            ? _Outils(
                menu: menu,
                chercher: chercher,
                ecouter: () => confort
                    ? _montrer(_ecouter)
                    : _pousser('Écouter', EcouterView(onRefresh: _rafraichir)),
              )
            : titres || (lire && _page == _pause)
            ? AppBar(
                leading: BackButton(
                  onPressed: () => _montrer(onglet, _couverture),
                ),
                centerTitle: true,
                titleSpacing: 0,
                title: const ManchetteRetour(),
                actions: titres
                    ? [
                        IconButton(
                          tooltip: 'La collection',
                          icon: const Icon(Icons.calendar_today_outlined),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => const CollectionScreen(),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Chercher dans le journal',
                          icon: const Icon(Icons.search),
                          onPressed: chercher,
                        ),
                      ]
                    : [
                        IconButton(
                          tooltip: 'Taille du texte',
                          onPressed: () => tailleDuTexte(context),
                          icon: Text(
                            'Aa',
                            textScaler: TextScaler.noScaling,
                            style: context.typo.titreCarte.copyWith(
                              fontSize: 23,
                            ),
                          ),
                        ),
                      ],
              )
            : JournalTopBar(onMenu: menu, onSearch: chercher),
        body: Cadre(
          cote: cote,
          colonne: cote == null ? null : barre,
          child: AnimatedSwitcher(
            duration: tempsDuPli(context),
            switchInCurve: Curves.easeOut,
            child: KeyedSubtree(
              key: ValueKey((
                onglet,
                couverture ? _couverture : (titres ? _titres : null),
              )),
              child: _BordRetour(
                retour: lire && !couverture
                    ? () => _montrer(onglet, _couverture)
                    : null,
                child: switch (onglet) {
                  _dossiers => const DossiersView(),
                  _aFaire => const AFaireView(),
                  _secours => const SecoursView(),
                  _ecouter => EcouterView(onRefresh: _rafraichir),
                  _ when couverture => Couverture(
                    rafraichir: _rafraichir,
                    tout: () => _toutLeJournal('haut'),
                    pause: () => _aller(_pause),
                    deplier: (pli, choix) {
                      _pli = (pli, choix);
                      _montrer(onglet, _titres);
                    },
                  ),
                  _ when titres => LesTitres(
                    pli: _pli!.$1,
                    choix: _pli!.$2,
                    rubriques: menu,
                  ),
                  _ when _page == _pause => PauseView(
                    onTout: _toutLeJournal,
                    onRefresh: _rafraichir,
                  ),
                  _ => _leJournal(),
                },
              ),
            ),
          ),
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BarreEcoute(messagesSeuls: onglet == _ecouter, seule: cote != null),
            if (cote == null) barre,
          ],
        ),
      ),
    );
  }

  /// « Le Journal » : le bandeau, puis la une ou une rubrique.
  Widget _leJournal() {
    final journal = context.watch<JournalController>();
    final category = _page == _une ? null : journal.bySlug(_page);
    final page = category == null ? _une : _page;
    return Column(
      children: [
        NavStrip(
          items: [
            (_couverture, 'À la une'),
            (_une, 'Tout le journal'),
            for (final slug in AppConfig.navRubriques)
              if (journal.bySlug(slug) case final c?) (slug, c.name),
          ],
          selected: page,
          onSelect: (cle) => _montrer(_journal, cle),
        ),
        Expanded(
          child: AnimatedSwitcher(
            duration: tempsDuPli(context),
            switchInCurve: Curves.easeOut,
            child: KeyedSubtree(
              key: ValueKey(page),
              child: category != null
                  ? ChangeNotifierProvider.value(
                      value: _feedFor(category.id),
                      child: RubriqueView(title: category.name),
                    )
                  : UneView(onRubrique: _ouvrirRubrique),
            ),
          ),
        ),
      ],
    );
  }
}

/// Sur iPhone, glisser depuis le bord gauche revient à la couverture, comme
/// d'une page ouverte par-dessus une autre. Android a son propre geste.
class _BordRetour extends StatefulWidget {
  const _BordRetour({required this.retour, required this.child});
  final VoidCallback? retour;
  final Widget child;

  static bool actif(BuildContext context) =>
      Theme.of(context).platform == TargetPlatform.iOS;

  @override
  State<_BordRetour> createState() => _BordRetourState();
}

class _BordRetourState extends State<_BordRetour> {
  double _chemin = 0;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.child,
      if (widget.retour != null && _BordRetour.actif(context))
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: 20,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            excludeFromSemantics: true,
            onHorizontalDragStart: (_) => _chemin = 0,
            onHorizontalDragUpdate: (d) => _chemin += d.delta.dx,
            onHorizontalDragEnd: (d) {
              if (_chemin > 60) widget.retour?.call();
            },
          ),
        ),
    ],
  );
}

class _Outils extends StatelessWidget implements PreferredSizeWidget {
  const _Outils({
    required this.menu,
    required this.chercher,
    required this.ecouter,
  });
  final VoidCallback menu, chercher, ecouter;
  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: LayoutBuilder(
        builder: (context, c) {
          final afficher =
              c.maxWidth >= 350 &&
              MediaQuery.textScalerOf(context).scale(10) <= 13;
          final taille = context.watch<Reglages>().grandConfort ? 56.0 : 48.0;
          return IconButtonTheme(
            data: IconButtonThemeData(
              style: IconButton.styleFrom(
                minimumSize: Size.square(taille),
                padding: EdgeInsets.zero,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  tooltip: 'Menu',
                  icon: const Icon(Icons.menu),
                  onPressed: menu,
                ),
                IconButton(
                  tooltip: 'Chercher dans le journal',
                  icon: const Icon(Icons.search),
                  onPressed: chercher,
                ),
                IconButton(
                  tooltip: 'Taille du texte',
                  icon: Text(
                    'Aa',
                    textScaler: TextScaler.noScaling,
                    style: context.typo.titreCarte.copyWith(fontSize: 23),
                  ),
                  onPressed: () => tailleDuTexte(context),
                ),
                IconButton(
                  tooltip: 'Mes favoris',
                  icon: const Icon(Icons.bookmark_border),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const FavoritesScreen(),
                    ),
                  ),
                ),
                if (afficher)
                  TextButton.icon(
                    onPressed: ecouter,
                    icon: const Icon(Icons.headphones_outlined),
                    label: const Text('Écouter'),
                  )
                else
                  IconButton(
                    tooltip: 'Écouter',
                    icon: const Icon(Icons.headphones_outlined),
                    onPressed: ecouter,
                  ),
              ],
            ),
          );
        },
      ),
    ),
  );
}
