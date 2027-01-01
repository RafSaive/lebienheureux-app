import 'package:flutter/material.dart';

import '../models/article.dart';
import '../models/feuille.dart';
import 'coin_corne.dart';
import '../screens/article_reader.dart';
import '../theme.dart';
import '../util/garde_place.dart';
import 'journal_bits.dart';
import 'touche.dart';

/// Ouvre un article ; on peut ensuite glisser vers les articles voisins de [list].
void openArticle(
  BuildContext context,
  List<Article> list,
  Article article, {
  Feuille feuille = Feuille.liste,
}) {
  ArticleTouche(article.id, context).dispatch(context);
  final index = list.indexWhere((a) => a.id == article.id);
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ArticleReader(
        articles: index < 0 ? [article] : List<Article>.unmodifiable(list),
        feuille: feuille,
        initialIndex: index < 0 ? 0 : index,
      ),
    ),
  );
}

/// Ce qu'on touche pour ouvrir un article, dans une liste.
class TuileArticle extends StatelessWidget {
  const TuileArticle({
    super.key,
    required this.list,
    required this.article,
    required this.child,
    this.feuille = Feuille.liste,
  });

  final List<Article> list;
  final Feuille feuille;
  final Article article;
  final Widget child;

  @override
  Widget build(BuildContext context) => Touche(
    onTap: () => openArticle(context, list, article, feuille: feuille),
    splashColor: context.encres.papierCreux,
    highlightColor: context.encres.papierCreux.withValues(alpha: 0.5),
    child: CoinCorne(id: article.id, child: child),
  );
}

/// L'article de une : grande photo, crédit, titre, signe et chapô.
class UneTile extends StatelessWidget {
  const UneTile({
    super.key,
    required this.article,
    required this.list,
    this.pastille,
    this.pale = false,
    this.feuille = Feuille.liste,
  });

  final Article article;
  final List<Article> list;
  final String? pastille;
  final bool pale;
  final Feuille feuille;

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    return TuileArticle(
      feuille: feuille,
      list: list,
      article: article,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Opacity(
            opacity: pale ? AvecVignette.palie : 1,
            child: ArticleImage(
              url: article.imageUrl,
              semanticLabel: article.imageAlt,
            ),
          ),
          if (article.imageCredit.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(article.imageCredit, style: context.typo.credit),
            ),
          const SizedBox(height: 12),
          Text(
            article.title,
            style: context.typo.titreUne.copyWith(
              color: pale ? e.encrePale : null,
            ),
          ),
          const SizedBox(height: 8),
          Signe(article: article, pastille: pastille, pale: pale),
          if (article.excerpt.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              article.excerpt,
              style: context.typo.resume.copyWith(
                fontSize: 16.5,
                color: pale ? e.encrePale : null,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Titre + signe, avec le chapô si [resume].
class TitreTile extends StatelessWidget {
  const TitreTile({
    super.key,
    required this.article,
    required this.list,
    this.resume = false,
    this.pastille,
    this.pale = false,
    this.feuille = Feuille.liste,
  });

  final Article article;
  final List<Article> list;
  final bool resume;
  final String? pastille;
  final bool pale;
  final Feuille feuille;

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    return TuileArticle(
      feuille: feuille,
      list: list,
      article: article,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            article.title,
            style: context.typo.titreCarte.copyWith(
              color: pale ? e.encrePale : null,
            ),
          ),
          const SizedBox(height: 6),
          Signe(article: article, pastille: pastille, pale: pale),
          if (resume && article.excerpt.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              article.excerpt,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: context.typo.resume.copyWith(
                color: pale ? e.encrePale : null,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Photo puis titre et signe : premier article des blocs de rubrique,
/// « Les jours précédents », favoris.
class PhotoTile extends StatelessWidget {
  const PhotoTile({
    super.key,
    required this.article,
    required this.list,
    this.pastille,
    this.pale = false,
  });

  final Article article;
  final List<Article> list;
  final String? pastille;
  final bool pale;

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    return TuileArticle(
      list: list,
      article: article,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Opacity(
            opacity: pale ? AvecVignette.palie : 1,
            child: ArticleImage(
              url: article.imageUrl ?? article.thumbUrl,
              semanticLabel: article.imageAlt,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            article.title,
            style: context.typo.titreCarte.copyWith(
              color: pale ? e.encrePale : null,
            ),
          ),
          const SizedBox(height: 6),
          Signe(article: article, pastille: pastille, pale: pale),
        ],
      ),
    );
  }
}

/// Une petite photo à droite du titre. En grands caractères, elle passe
/// au-dessus, en pleine largeur : le titre a besoin de la place.
class AvecVignette extends StatelessWidget {
  const AvecVignette({
    super.key,
    required this.article,
    required this.child,
    this.pale = false,
    this.locale = false,
  });

  final Article article;
  final bool locale;
  final Widget child;

  /// Un article déjà lu : sa photo pâlit avec son titre.
  final bool pale;

  static const palie = 0.45;

  static const _largeur = 108.0;

  @override
  Widget build(BuildContext context) {
    final petite = MediaQuery.textScalerOf(context).scale(10) <= 12;
    final url = petite
        ? article.thumbUrl ?? article.imageUrl
        : article.imageUrl ?? article.thumbUrl;
    if (url == null) return child;
    final photo = Opacity(
      opacity: pale ? palie : 1,
      child: ArticleImage(
        url: url,
        semanticLabel: article.imageAlt,
        locale: locale,
      ),
    );
    if (!petite) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [photo, const SizedBox(height: 10), child],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: child),
        const SizedBox(width: 14),
        SizedBox(width: _largeur, child: photo),
      ],
    );
  }
}

/// Titre, signe et petite photo : titres de tête, rubriques et suite d'une
/// journée.
class VignetteTile extends StatelessWidget {
  const VignetteTile({
    super.key,
    required this.article,
    required this.list,
    this.resume = false,
    this.aLaUne = false,
    this.pastille,
    this.pale = false,
  });

  final Article article;
  final List<Article> list;
  final bool resume;

  /// Article épinglé par la rédaction : filet rouge et mention « À la une ».
  final bool aLaUne;
  final String? pastille;
  final bool pale;

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    final contenu = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (aLaUne) ...[
          Text(
            'À LA UNE',
            style: context.typo.signe.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 6),
        ],
        AvecVignette(
          article: article,
          pale: pale,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                article.title,
                style: context.typo.titreCarte.copyWith(
                  color: pale ? e.encrePale : null,
                ),
              ),
              const SizedBox(height: 6),
              Signe(article: article, pastille: pastille, pale: pale),
            ],
          ),
        ),
        if (resume && article.excerpt.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            article.excerpt,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: context.typo.resume.copyWith(
              color: pale ? e.encrePale : null,
            ),
          ),
        ],
      ],
    );
    return TuileArticle(
      list: list,
      article: article,
      child: aLaUne
          ? Container(
              padding: const EdgeInsets.only(top: 10),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: e.rouge, width: 3)),
              ),
              child: contenu,
            )
          : contenu,
    );
  }
}

/// Carte des pages de rubrique : photo pleine largeur, titre en blanc sur
/// un dégradé sombre.
class OverlayTile extends StatelessWidget {
  const OverlayTile({super.key, required this.article, required this.list});

  final Article article;
  final List<Article> list;

  @override
  Widget build(BuildContext context) {
    return TuileArticle(
      list: list,
      article: article,
      child: Stack(
        children: [
          ArticleImage(url: article.thumbUrl, semanticLabel: article.imageAlt),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.25, 1],
                  colors: [Color(0x00000000), Color(0xE6000000)],
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  article.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: context.typo.titreCarte.copyWith(
                    color: Colors.white,
                    fontSize: 21,
                  ),
                ),
                const SizedBox(height: 6),
                Signe(article: article, color: const Color(0xFFE5E7EB)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
