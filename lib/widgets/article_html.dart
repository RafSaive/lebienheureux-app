import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:provider/provider.dart';

import '../services/lexique.dart';
import '../services/liens.dart';
import '../theme.dart';
import '../util/html_text.dart';
import 'image_fondue.dart';
import 'touche.dart';

/// Contenu HTML d'un article ou d'une page, mis en forme comme sur le site.
/// En mode [sliver], le contenu est construit au fil du défilement, ce qui
/// garde les longs articles fluides.
class ArticleHtml extends StatefulWidget {
  const ArticleHtml(
    this.html, {
    super.key,
    this.sliver = false,
    this.lexique = false,
  });

  final String html;
  final bool sliver;

  /// Souligne les mots expliqués par la rédaction.
  final bool lexique;

  @override
  State<ArticleHtml> createState() => _ArticleHtmlState();
}

class _ArticleHtmlState extends State<ArticleHtml> {
  late String _html = _preparer();

  String _preparer() {
    final html = insecablesHtml(widget.html);
    return widget.lexique ? context.read<Lexique>().souligner(html) : html;
  }

  @override
  void didUpdateWidget(ArticleHtml avant) {
    super.didUpdateWidget(avant);
    if (avant.html != widget.html || avant.lexique != widget.lexique) {
      _html = _preparer();
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    final rouge = _css(e.rouge);
    return HtmlWidget(
      _html,
      renderMode: widget.sliver ? RenderMode.sliverList : RenderMode.column,
      textStyle: e.typo.corps,
      factoryBuilder: _ImagesGardees.new,
      // Les couleurs dépendent de l'édition (jour, nuit, grand confort).
      rebuildTriggers: [e, _html],
      customWidgetBuilder: (element) {
        switch (element.localName) {
          case 'iframe':
            return CarteExterne.depuisIframe(element.attributes);
          case 'video':
            final source =
                element.attributes['src'] ??
                element.querySelector('source')?.attributes['src'];
            return source == null
                ? null
                : CarteExterne(titre: 'Voir la vidéo', url: source);
          case 'blockquote' when element.classes.contains('twitter-tweet'):
            final liens = element.querySelectorAll('a');
            return CarteExterne(
              titre: 'Voir le message sur X',
              texte: element.querySelector('p')?.text.trim(),
              url: liens.isEmpty ? '' : liens.last.attributes['href'] ?? '',
            );
        }
        return null;
      },
      customStylesBuilder: (element) => switch (element.localName) {
        'p' => const {'margin': '0 0 16px'},
        'h2' => const {
          'font-family': Fonts.titre,
          'font-weight': '600',
          'font-size': '24px',
          'line-height': '30px',
          'margin': '34px 0 12px',
        },
        'h3' || 'h4' => const {
          'font-family': Fonts.titre,
          'font-weight': '600',
          'font-size': '20px',
          'line-height': '26px',
          'margin': '26px 0 10px',
        },
        'a' when element.classes.contains('mot') => {
          'color': _css(e.encre),
          'text-decoration': 'underline dotted ${_css(e.rouge)}',
        },
        'a' => {'color': rouge, 'text-decoration': 'none'},
        'strong' || 'b' => const {'font-weight': '600'},
        'li' => const {'margin': '0 0 8px'},
        'figure' => const {'margin': '20px 0'},
        'figcaption' => {
          'font-family': Fonts.sans,
          'font-size': '12px',
          'line-height': '16px',
          'color': _css(e.encrePale),
          'margin': '6px 0 0',
        },
        'aside' when element.classes.contains('repere') => {
          'background-color': _css(e.papierCreux),
          'border-left': '4px solid $rouge',
          'padding': '14px 16px 0',
          'margin': '20px 0',
        },
        'blockquote' => {
          'margin': '20px 0',
          'padding': '0 0 0 14px',
          'border-left': '3px solid $rouge',
          'font-style': 'italic',
        },
        'th' => {
          'font-family': Fonts.sans,
          'font-size': '13px',
          'line-height': '18px',
          'font-weight': '700',
          'text-align': 'left',
          'vertical-align': 'bottom',
          'padding': '8px 8px 8px 0',
          'border-bottom': '1px solid ${_css(e.encre)}',
        },
        'td' => {
          'font-family': Fonts.sans,
          'font-size': '14px',
          'line-height': '20px',
          'vertical-align': 'top',
          'padding': '8px 8px 8px 0',
          'border-bottom': '1px solid ${_css(e.filet)}',
        },
        'hr' => {
          'border-top': '1px solid ${_css(e.filet)}',
          'margin': '24px 0',
        },
        _ => null,
      },
      onTapUrl: (url) => ouvrirLien(context, url),
    );
  }

  static String _css(Color c) {
    String hex(double v) => (v * 255).round().toRadixString(16).padLeft(2, '0');
    return '#${hex(c.r)}${hex(c.g)}${hex(c.b)}';
  }
}

/// Les images du texte passent par le même cache que les autres : celles du
/// journal emporté s'affichent sans réseau.
class _ImagesGardees extends WidgetFactory {
  @override
  ImageProvider? imageProviderFromNetwork(String url) =>
      url.isEmpty ? null : CachedNetworkImageProvider(url);

  /// Le même fondu qu'ailleurs dans le journal.
  @override
  Widget? buildImageWidget(BuildTree tree, ImageSource src) {
    if (!src.url.startsWith('http')) return super.buildImageWidget(tree, src);
    final legende = src.image?.alt ?? src.image?.title;
    return ImageFondue(
      image: imageProviderFromNetwork(src.url)!,
      fit: BoxFit.fill,
      semanticLabel: legende,
      excludeFromSemantics: legende == null,
      siPanne: (context) =>
          onErrorBuilder(context, tree, null, src) ?? const SizedBox.shrink(),
    );
  }
}

/// Vidéo ou message hébergé ailleurs. L'app ne charge rien chez YouTube ou X
/// tant qu'on n'a pas touché la carte : ni vignette, ni pisteur.
class CarteExterne extends StatelessWidget {
  const CarteExterne({
    super.key,
    required this.titre,
    required this.url,
    this.texte,
  });

  final String titre;
  final String? texte;
  final String url;

  static CarteExterne? depuisIframe(Map<Object, String> attributs) {
    final src = attributs['src'] ?? attributs['data-src'];
    final uri = src == null ? null : Uri.tryParse(src);
    if (uri == null || !uri.hasScheme) return null;
    final sujet = attributs['title'];
    final s = uri.pathSegments;
    if (uri.host.contains('youtube') && s.length >= 2 && s[0] == 'embed') {
      return CarteExterne(
        titre: 'Voir la vidéo sur YouTube',
        texte: sujet,
        url: 'https://www.youtube.com/watch?v=${s[1]}',
      );
    }
    if (uri.host.contains('vimeo') && s.isNotEmpty) {
      return CarteExterne(
        titre: 'Voir la vidéo sur Vimeo',
        texte: sujet,
        url: 'https://vimeo.com/${s.last}',
      );
    }
    final hote = uri.host.replaceFirst(RegExp(r'^(www|embed|player)\.'), '');
    return CarteExterne(titre: 'Ouvrir sur $hote', texte: sujet, url: src!);
  }

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Material(
        color: e.papierCreux,
        child: Touche(
          onTap: url.isEmpty ? null : () => ouvrirLien(context, url),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(border: Border.all(color: e.filet)),
            child: Row(
              children: [
                Icon(Icons.play_circle_outline, color: e.rouge, size: 34),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (texte != null && texte!.isNotEmpty) ...[
                        Text(texte!, style: e.typo.resume),
                        const SizedBox(height: 6),
                      ],
                      Text(
                        '$titre ›',
                        style: e.typo.bouton.copyWith(color: e.rouge),
                      ),
                      const SizedBox(height: 2),
                      Text('S’ouvre hors du journal', style: e.typo.credit),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
