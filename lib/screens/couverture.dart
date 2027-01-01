import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/article.dart';
import '../models/feuille.dart';
import '../widgets/coin_corne.dart';
import '../models/pli.dart';
import '../state/feed_controller.dart';
import '../state/horloge.dart';
import '../state/memoire.dart';
import '../theme.dart';
import '../util/dates.dart';
import '../widgets/barre_ecoute.dart';
import '../widgets/journal_bits.dart';
import '../widgets/manchette.dart';
import '../widgets/mise_en_page.dart';
import '../widgets/tiles.dart';
import '../widgets/touche.dart';
import 'numeros_screen.dart';
import 'pause_view.dart';
import 'search_screen.dart';

/// La couverture et les titres se partagent la même feuille imprimée.
class Couverture extends StatelessWidget {
  const Couverture({
    super.key,
    required this.rafraichir,
    required this.tout,
    required this.pause,
    required this.rubriques,
  });
  final Future<void> Function() rafraichir;
  final VoidCallback tout, pause, rubriques;

  @override
  Widget build(BuildContext context) {
    final flux = context.watch<FeedController>();
    final articles = flux.articles;
    final date = context.watch<Horloge>().maintenant;
    final memoire = context.watch<Memoire>();
    final e = context.encres;
    if (articles.isEmpty) {
      return flux.loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                CapybaraMessage(
                  title: 'Le journal n’est pas encore arrivé.',
                  text: flux.error,
                  action: 'Réessayer',
                  onAction: rafraichir,
                ),
              ],
            );
    }
    final pli = Pli(articles, date, memoire.derniereVisite);
    final numero = pli.complet.articles;
    final aJour = pli.premier.articles.isEmpty && !flux.offline;
    final selection = pli.premier.articles.isEmpty ? pli.complet : pli.premier;
    final suite = selection.articles
        .where((a) => a.id != pli.une.id)
        .firstOrNull;
    final ouvert = deuxPages(context) != null;
    final enCours =
        articles.where((a) {
          final position = memoire.lecture(a.id)?.position ?? 0;
          return position > .05 && position < .85;
        }).toList()..sort(
          (a, b) => memoire
              .lecture(b.id)!
              .luLe
              .compareTo(memoire.lecture(a.id)!.luLe),
        );
    final reprise = enCours.firstOrNull;
    // Si la première page ne suffit pas, demander la suite de la journée
    // entière, indépendamment de l'article que le lecteur ouvrira.
    if (articles.length == numero.length &&
        flux.hasMore &&
        !flux.loading &&
        !flux.loadingMore &&
        !flux.suiteEnPanne) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && identical(flux.articles, articles)) {
          flux.loadMore();
        }
      });
    }
    void deplier() {
      Navigator.push(
        context,
        PageRouteBuilder<void>(
          transitionDuration: tempsDuPli(context),
          reverseTransitionDuration: tempsDuPli(context),
          pageBuilder: (_, _, _) =>
              LesTitres(pli: pli, choix: selection, rubriques: rubriques),
          transitionsBuilder: (_, animation, _, page) => SlideTransition(
            position: Tween(
              begin: const Offset(0, .15),
              end: Offset.zero,
            ).chain(CurveTween(curve: Curves.easeOut)).animate(animation),
            child: FadeTransition(opacity: animation, child: page),
          ),
        ),
      );
    }

    if (aJour) {
      final edition = context.read<Horloge>().moment.libelle;
      return RefreshIndicator(
        onRefresh: rafraichir,
        child: DoublePage(
          nom: 'a-jour',
          marge: ouvert
              ? 16
              : margeLaterale(context).clamp(22, double.infinity),
          debut: [
            Text(edition.toUpperCase(), style: context.typo.rubrique),
            const SizedBox(height: 8),
            Text(
              'Le journal est à jour',
              style: context.typo.titreUne.copyWith(
                fontSize: 33,
                height: 1.04,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Aucun nouvel article depuis votre dernière visite.',
              style: context.typo.resume.copyWith(fontSize: 18),
            ),
            const SizedBox(height: 14),
            LigneTitre(article: numero.first, articles: numero, grand: true),
          ],
          suite: [
            _Porte(
              numero.length == 1
                  ? 'Voir le titre'
                  : 'Voir les ${titres(numero.length)}',
              Icons.newspaper_outlined,
              deplier,
            ),
            if (reprise != null)
              _Porte(
                'Reprendre ma lecture',
                Icons.auto_stories_outlined,
                () => openArticle(context, articles, reprise),
              ),
            _Porte(
              'Le numéro d’hier',
              Icons.calendar_today_outlined,
              () => ouvrirNumero(
                context,
                DateTime(date.year, date.month, date.day - 1),
              ),
            ),
            _Porte('Tout le journal', Icons.menu_book_outlined, tout),
            const SizedBox(height: 16),
            _Durees(pause),
          ],
        ),
      );
    }
    final dateStyle = context.typo.rubrique.copyWith(
      fontSize: 12.5,
      color: e.titre,
    );
    final manchette = [
      const Center(child: Manchette(size: 33)),
      Container(
        margin: const EdgeInsets.only(top: 11, bottom: 12),
        padding: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: e.titre, width: 2),
            bottom: BorderSide(color: e.titre),
          ),
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          children: [
            Text(
              dateLongue(pli.jour).replaceFirst(' 1 ', ' 1er ').toUpperCase(),
              style: dateStyle,
            ),
            Text(
              'N° ${chiffresRomains(numeroDuJour(pli.jour))}',
              style: dateStyle,
            ),
          ],
        ),
      ),
      if (flux.offline)
        Text(
          'Hors ligne · copie du ${jourMois(pli.jour)}',
          style: context.typo.note,
        ),
      Vedette(article: pli.une, articles: numero),
    ];
    final dessous = [
      if (ouvert) const SizedBox(height: 10),
      Poignee(
        texte: flux.offline ? titres(numero.length) : pli.annonce,
        action: 'Déplier',
        ouvrir: deplier,
      ),
      if (suite != null)
        LigneTitre(article: suite, articles: selection.articles, grand: true),
      if (flux.suiteEnPanne && flux.hasMore)
        TextButton(
          onPressed: flux.loadMore,
          child: const Text('Réessayer de charger la suite'),
        ),
      if (DateUtilsJour.jour(date).isAfter(premierJour))
        _Porte(
          'Le numéro d’hier',
          Icons.calendar_today_outlined,
          () => ouvrirNumero(
            context,
            DateTime(date.year, date.month, date.day - 1),
          ),
        ),
      _Porte('Tout le journal', Icons.newspaper_outlined, tout),
      if (!ouvert && MediaQuery.sizeOf(context).height < 470) _Durees(pause),
    ];
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: rafraichir,
            child: DoublePage(
              nom: 'couverture',
              haut: 0,
              marge: 0,
              debut: [for (final enfant in manchette) _Marge(enfant)],
              suite: [
                for (final enfant in dessous)
                  enfant is Poignee ? enfant : _Marge(enfant),
              ],
            ),
          ),
        ),
        if (ouvert)
          EnRegard(gauche: _Durees(pause), droite: const SizedBox.shrink())
        else if (MediaQuery.sizeOf(context).height >= 470)
          _Durees(pause),
      ],
    );
  }
}

class _Marge extends StatelessWidget {
  const _Marge(this.enfant);
  final Widget enfant;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(
      horizontal: deuxPages(context) != null
          ? 22
          : margeLaterale(context).clamp(22, double.infinity),
    ),
    child: enfant,
  );
}

class _Durees extends StatelessWidget {
  const _Durees(this.pause);
  final VoidCallback pause;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: context.encres.titre)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: LayoutBuilder(
        builder: (context, c) {
          final grand =
              MediaQuery.textScalerOf(context).scale(10) > 13 ||
              c.maxWidth < 308;
          final nom = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!grand) ...[
                const Icon(Icons.schedule, size: 21),
                const SizedBox(width: 6),
              ],
              Text(
                'Ma pause',
                style: context.typo.bouton.copyWith(
                  color: context.encres.titre,
                ),
              ),
            ],
          );
          final choix = ChoixDuree(apresChoix: pause);
          if (grand) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [nom, choix],
            );
          }
          return Row(
            children: [
              nom,
              const SizedBox(width: 10),
              Expanded(child: choix),
            ],
          );
        },
      ),
    ),
  );
}

class _Porte extends StatelessWidget {
  const _Porte(this.nom, this.icone, this.ouvrir);
  final String nom;
  final IconData icone;
  final VoidCallback ouvrir;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(nom),
    leading: Icon(icone),
    trailing: const Icon(Icons.arrow_forward),
    onTap: ouvrir,
  );
}

/// Le geste commence sur la poignée seule. Le pouce décide au relâcher.
class Poignee extends StatefulWidget {
  const Poignee({
    super.key,
    required this.texte,
    required this.action,
    required this.ouvrir,
  });
  final String texte, action;
  final VoidCallback? ouvrir;

  @override
  State<Poignee> createState() => _PoigneeState();
}

class _PoigneeState extends State<Poignee> {
  double? _depart;
  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    final style = context.typo.bouton.copyWith(color: e.rouge, fontSize: 15);
    final deplier = widget.action == 'Déplier';
    final ouvert = widget.ouvrir;
    return Material(
      color: e.pli,
      child: Touche(
        onTap: ouvert,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: e.rouge, width: 1.5)),
          ),
          child: Stack(
            children: [
              if (deplier)
                const Positioned(top: 0, right: 0, child: Coin(taille: 15)),
              if (deplier)
                Align(
                  alignment: Alignment.topCenter,
                  child: Container(
                    margin: const EdgeInsets.only(top: 4),
                    width: 34,
                    height: 5,
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(color: e.rouge, width: 2),
                        bottom: BorderSide(color: e.rouge),
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(21, 17, 17, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.texte,
                        style: style.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (ouvert != null) ...[
                      const SizedBox(width: 6),
                      Text(widget.action, style: style),
                      Icon(Icons.keyboard_arrow_down, color: e.rouge),
                    ],
                  ],
                ),
              ),
              if (deplier)
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      width: 80,
                      height: 44,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        excludeFromSemantics: true,
                        dragStartBehavior: DragStartBehavior.down,
                        onVerticalDragStart: deplier
                            ? (d) => _depart = d.globalPosition.dx >= 24
                                  ? d.globalPosition.dy
                                  : null
                            : null,
                        onVerticalDragEnd: deplier
                            ? (d) {
                                if (_depart != null &&
                                    _depart! - d.globalPosition.dy >= 36) {
                                  ouvert?.call();
                                }
                                _depart = null;
                              }
                            : null,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class Vedette extends StatelessWidget {
  const Vedette({super.key, required this.article, required this.articles});
  final Article article;
  final List<Article> articles;
  @override
  Widget build(BuildContext context) {
    final photo = article.imageUrl ?? article.thumbUrl;
    return TuileArticle(
      feuille: Feuille.numero,
      list: articles,
      article: article,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (photo != null) ...[
            ArticleImage(
              url: photo,
              semanticLabel: article.imageAlt,
              format: 1.87,
            ),
            const SizedBox(height: 12),
          ],
          Wrap(
            spacing: 9,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                color: context.encres.rouge,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
                  'À LA UNE',
                  style: context.typo.rubrique.copyWith(
                    color: context.encres.papier,
                  ),
                ),
              ),
              if (article.rubrique != null)
                Text(
                  article.rubrique!.toUpperCase(),
                  style: context.typo.rubrique,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            article.title,
            style: context.typo.titreUne.copyWith(
              fontSize: 33,
              height: 1.01,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
        ],
      ),
    );
  }
}

class LigneTitre extends StatelessWidget {
  const LigneTitre({
    super.key,
    required this.article,
    required this.articles,
    this.grand = false,
  });
  final Article article;
  final List<Article> articles;
  final bool grand;

  @override
  Widget build(BuildContext context) {
    final lu = context.select<Memoire, bool>(
      (m) => m.lecture(article.id) != null,
    );
    final pale = lu ? context.encres.encrePale : null;
    final url = article.thumbUrl ?? article.imageUrl;
    final photo = url == null
        ? null
        : Opacity(
            opacity: lu ? .55 : 1,
            child: ArticleImage(
              url: url,
              semanticLabel: article.imageAlt,
              format: 1.3,
            ),
          );
    final texte = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          children: [
            Text(
              [
                heure(article.date),
                ?article.rubrique,
              ].join(' · ').toUpperCase(),
              style: context.typo.rubrique.copyWith(
                fontSize: 12.5,
                color: pale,
              ),
            ),
            if (lu) Text('Lu', style: context.typo.note),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          article.title,
          style: context.typo.titreCarte.copyWith(
            fontSize: grand ? 22 : 20,
            height: 1.065,
            color: pale,
          ),
        ),
      ],
    );
    return TuileArticle(
      feuille: Feuille.pli,
      list: articles,
      article: article,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: context.encres.filet)),
        ),
        child: photo == null
            ? texte
            : MediaQuery.textScalerOf(context).scale(10) > 15
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [photo, const SizedBox(height: 10), texte],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: texte),
                  const SizedBox(width: 13),
                  SizedBox(width: grand ? 93 : 88, child: photo),
                ],
              ),
      ),
    );
  }
}

class LesTitres extends StatefulWidget {
  const LesTitres({
    super.key,
    required this.pli,
    required this.choix,
    required this.rubriques,
  });
  final Pli pli;
  final ChoixPli choix;
  final VoidCallback rubriques;

  @override
  State<LesTitres> createState() => _LesTitresState();
}

class _LesTitresState extends State<LesTitres> {
  late ChoixPli choix = widget.choix;

  Future<void> changer() async {
    final autre = await showModalBottomSheet<ChoixPli>(
      context: context,
      useSafeArea: true,
      sheetAnimationStyle: animationJournal(context),
      builder: (context) => SafeArea(
        child: ListView(
          key: const PageStorageKey('heures'),
          shrinkWrap: true,
          children: [
            for (final c in widget.pli.options)
              ListTile(
                title: Text(c.titre),
                trailing: c.articles.length == choix.articles.length
                    ? const Icon(Icons.check)
                    : null,
                subtitle: Text(titres(c.articles.length)),
                onTap: () => Navigator.pop(context, c),
              ),
          ],
        ),
      ),
    );
    if (mounted && autre != null) setState(() => choix = autre);
  }

  @override
  Widget build(BuildContext context) {
    final liste = choix.articles;
    final n = liste.length;
    final haut = [
      Text(
        dateLongue(widget.pli.jour).replaceFirst(' 1 ', ' 1er ').toUpperCase(),
        style: context.typo.rubrique,
      ),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            n == 1 ? 'Le titre' : 'Les ${titres(n)}',
            style: context.typo.titreUne.copyWith(
              fontSize: 32,
              fontWeight: FontWeight.bold,
            ),
          ),
          TextButton.icon(
            onPressed: () {
              Navigator.pop(context);
              widget.rubriques();
            },
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.expand_more),
            label: const Text('Rubriques'),
          ),
        ],
      ),
      const SizedBox(height: 6),
    ];
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: 0,
        title: Text(
          'Journal',
          style: context.typo.bouton.copyWith(color: context.encres.titre),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(color: context.encres.filet),
        ),
        actions: [
          IconButton(
            tooltip: 'La collection',
            icon: const Icon(Icons.calendar_today_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const CollectionScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Chercher dans le journal',
            icon: const Icon(Icons.search),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const SearchScreen()),
            ),
          ),
        ],
      ),
      bottomNavigationBar: const BarreEcoute(seule: true),
      body: Cadre(
        child: Builder(
          builder: (context) {
            final milieu = (n / 2).ceil();
            Widget ligne(Article a) =>
                _Marge(LigneTitre(article: a, articles: liste));
            return DoublePage(
              key: ValueKey(n),
              nom: 'pli-$n',
              marge: 0,
              haut: 14,
              debut: [
                for (final w in haut) _Marge(w),
                Poignee(
                  texte: choix.repere,
                  action: 'Changer',
                  ouvrir: widget.pli.options.length > 1 ? changer : null,
                ),
                for (final a in liste.take(milieu)) ligne(a),
              ],
              suite: [
                for (final a in liste.skip(milieu)) ligne(a),
                if (widget.pli.jour.isAfter(premierJour))
                  _Marge(
                    _Porte('La veille', Icons.calendar_today_outlined, () {
                      final j = widget.pli.jour;
                      ouvrirNumero(
                        context,
                        DateTime(j.year, j.month, j.day - 1),
                      );
                    }),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
