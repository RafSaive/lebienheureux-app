import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  static final _enBref = RegExp(
    r'<h[23][^>]*>\s*(?:<[^>]+>\s*)*En\s+bref(?:\s*:|\s*\u00a0:)?\s*(?:</[^>]+>\s*)*</h[23]>\s*(<ul\b[^>]*>[\s\S]*?</ul>)',
    caseSensitive: false,
  );

  String _preparer() {
    var html = insecablesHtml(widget.html);
    if (widget.lexique) html = context.read<Lexique>().souligner(html);
    return html.replaceAllMapped(
      _enBref,
      (m) => '<aside class="lbn-coupon">${m.group(1)}</aside>',
    );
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
          case 'table':
            return _construireTableau(element);
          case 'aside' when element.classes.contains('lbn-coupon'):
            return _construireCoupon(element);
          case 'pre':
            final code = element.text.replaceAll('\r\n', '\n').trimRight();
            return code.trim().isEmpty ? null : BlocCode(code: code);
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
        'a' => {'color': rouge, 'text-decoration': 'underline'},
        'code' => {
          // L'iPhone ne connaît pas « monospace ».
          'font-family': 'monospace, Menlo',
          'font-size': '15px',
          'background-color': _css(e.papierCreux),
          'padding': '1px 4px',
        },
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

  static final _espaces = RegExp(r'[ \t\r\n]+');

  static Widget? _construireTableau(dynamic element) {
    // On n'importe pas package:html directement : l'élément vient du parseur
    // interne de flutter_widget_from_html_core.
    // Cellules fusionnées, légende ou pied : le rendu d'origine les respecte.
    if (element.querySelector('[colspan], [rowspan], caption, tfoot') != null) {
      return null;
    }
    final entetesEls = () {
      final ths = (element.querySelectorAll('thead tr th') as List);
      if (ths.isNotEmpty) return ths;
      return element.querySelectorAll('thead tr td') as List;
    }();
    List<dynamic> entetesBruts = entetesEls;
    List<dynamic> lignesBrutes = element.querySelectorAll('tbody tr') as List;
    if (entetesBruts.isEmpty) {
      final toutes = element.querySelectorAll('tr') as List;
      if (toutes.isNotEmpty) {
        final premiere = toutes.first.children as List;
        if (premiere.isNotEmpty && premiere.every((c) => c.localName == 'th')) {
          entetesBruts = premiere;
          lignesBrutes = toutes.skip(1).toList();
        }
      }
    } else if (lignesBrutes.isEmpty) {
      final theadTr = element.querySelector('thead tr');
      lignesBrutes = [
        for (final tr in element.querySelectorAll('tr') as List)
          if (tr != theadTr) tr,
      ];
    }
    final entetes = [
      for (final th in entetesBruts)
        '${th.text}'.trim().replaceAll(_espaces, ' '),
    ];
    if (entetes.length < 2) return null;

    final lignes = <List<CelluleTableau>>[];
    for (final tr in lignesBrutes) {
      final cellules = <CelluleTableau>[
        for (final c in tr.children as List)
          if (c.localName == 'td' || c.localName == 'th')
            CelluleTableau(
              texte: '${c.text}'.trim().replaceAll(_espaces, ' '),
              html: '${c.innerHtml}'.trim(),
              riche: (c.children as List).isNotEmpty,
            ),
      ];
      if (cellules.isNotEmpty && cellules.any((c) => c.texte.isNotEmpty)) {
        lignes.add(cellules);
      }
    }
    if (lignes.isEmpty) return null;
    return TableauJournal(entetes: entetes, lignes: lignes);
  }

  static Widget? _construireCoupon(dynamic element) {
    final points = <CelluleTableau>[
      for (final li in element.querySelectorAll('li') as List)
        if ('${li.text}'.trim().replaceAll(_espaces, ' ') case final texte
            when texte.isNotEmpty)
          CelluleTableau(
            texte: texte,
            html: '${li.innerHtml}'.trim(),
            riche: (li.children as List).isNotEmpty,
          ),
    ];
    if (points.isEmpty) return null;
    return CouponEnBref(points: points);
  }
}

class CelluleTableau {
  const CelluleTableau({
    required this.texte,
    required this.html,
    required this.riche,
  });

  final String texte;
  final String html;
  final bool riche;
}

/// Un tableau d'article : mis en page comme dans le journal quand il reste
/// compact, ou transformé en fiches empilées dès qu'il a trop de colonnes,
/// trop de texte ou que le lecteur lit en grands caractères.
class TableauJournal extends StatelessWidget {
  const TableauJournal({
    super.key,
    required this.entetes,
    required this.lignes,
  });

  final List<String> entetes;
  final List<List<CelluleTableau>> lignes;

  int get _maxLigne {
    var max = 0;
    for (final l in lignes) {
      final longueur = l.fold(0, (s, c) => s + c.texte.length);
      if (longueur > max) max = longueur;
    }
    return max;
  }

  @override
  Widget build(BuildContext context) {
    final grands = MediaQuery.textScalerOf(context).scale(10) > 12;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: LayoutBuilder(
        builder: (context, c) {
          final etroit = c.maxWidth < 330;
          final enFiches =
              entetes.length >= 4 ||
              (entetes.length >= 3 && (grands || etroit || _maxLigne > 60)) ||
              (entetes.length == 2 && grands && _maxLigne > 55);
          return enFiches
              ? _fiches(context, grands || etroit)
              : _tableau(context);
        },
      ),
    );
  }

  Widget _fiches(BuildContext context, bool empilerChamps) {
    final e = context.encres;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: e.encre, width: 2),
          bottom: BorderSide(color: e.encre),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, ligne) in lignes.indexed) ...[
            if (i > 0) Divider(height: 1, color: e.filet),
            FicheTableau(
              entetes: entetes,
              ligne: ligne,
              empilerChamps: empilerChamps,
            ),
          ],
        ],
      ),
    );
  }

  Widget _tableau(BuildContext context) {
    final e = context.encres;
    final typo = context.typo;
    final styleEntete = typo.credit.copyWith(
      fontSize: 11.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.4,
    );
    final stylePremiere = typo.note.copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: e.titre,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final styleValeur = typo.note.copyWith(
      fontSize: 14,
      color: e.encre,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final cols = entetes.length;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: e.encre, width: 2),
          bottom: BorderSide(color: e.encre),
        ),
      ),
      child: Table(
        defaultVerticalAlignment: TableCellVerticalAlignment.top,
        border: TableBorder(horizontalInside: BorderSide(color: e.filet)),
        children: [
          TableRow(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: e.encre)),
            ),
            children: [
              for (var i = 0; i < cols; i++)
                Padding(
                  padding: EdgeInsets.fromLTRB(i == 0 ? 0 : 10, 9, 0, 9),
                  child: Text(entetes[i].toUpperCase(), style: styleEntete),
                ),
            ],
          ),
          for (final ligne in lignes)
            TableRow(
              children: [
                for (var i = 0; i < cols; i++)
                  Padding(
                    padding: EdgeInsets.fromLTRB(i == 0 ? 0 : 10, 9, 0, 9),
                    child: i < ligne.length
                        ? _TexteCellule(
                            cellule: ligne[i],
                            style: i == 0 ? stylePremiere : styleValeur,
                          )
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Une ligne de tableau large présentée comme une fiche lisible sur téléphone.
class FicheTableau extends StatelessWidget {
  const FicheTableau({
    super.key,
    required this.entetes,
    required this.ligne,
    required this.empilerChamps,
  });

  final List<String> entetes;
  final List<CelluleTableau> ligne;
  final bool empilerChamps;

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    final typo = context.typo;
    final styleTitre = typo.titreCarte.copyWith(fontSize: 18);
    final styleCle = typo.credit.copyWith(
      fontSize: 11.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.4,
    );
    final styleValeur = typo.note.copyWith(
      fontSize: 14.5,
      color: e.encre,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final nb = math.min(entetes.length, ligne.length);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (ligne.isNotEmpty)
            _TexteCellule(cellule: ligne.first, style: styleTitre),
          for (var i = 1; i < nb; i++)
            if (ligne[i].texte.isNotEmpty) ...[
              const SizedBox(height: 8),
              if (empilerChamps ||
                  entetes[i].length > 22 ||
                  ligne[i].texte.length > 28) ...[
                Text(entetes[i].toUpperCase(), style: styleCle),
                const SizedBox(height: 2),
                _TexteCellule(cellule: ligne[i], style: styleValeur),
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(entetes[i].toUpperCase(), style: styleCle),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 6,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: _TexteCellule(
                          cellule: ligne[i],
                          style: styleValeur,
                          alignerDroite: true,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
        ],
      ),
    );
  }
}

class _TexteCellule extends StatelessWidget {
  const _TexteCellule({
    required this.cellule,
    required this.style,
    this.alignerDroite = false,
  });

  final CelluleTableau cellule;
  final TextStyle style;
  final bool alignerDroite;

  @override
  Widget build(BuildContext context) {
    if (!cellule.riche) {
      return Text(
        cellule.texte,
        style: style,
        textAlign: alignerDroite ? TextAlign.right : TextAlign.left,
      );
    }
    final e = context.encres;
    return HtmlWidget(
      cellule.html,
      textStyle: style,
      customStylesBuilder: (el) => switch (el.localName) {
        'a' when el.classes.contains('mot') => {
          'color': _ArticleHtmlState._css(e.encre),
          'text-decoration':
              'underline dotted ${_ArticleHtmlState._css(e.rouge)}',
        },
        'a' => {
          'color': _ArticleHtmlState._css(e.rouge),
          'text-decoration': 'underline',
        },
        'strong' || 'b' => const {'font-weight': '600'},
        _ => null,
      },
      onTapUrl: (url) => ouvrirLien(context, url),
    );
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

  /// Puces et numéros de liste dans le rouge du journal.
  @override
  Widget? buildListMarker(
    BuildTree tree,
    InheritedProperties resolved,
    String listStyleType,
    int index,
  ) {
    if (listStyleType == 'none') return null;
    final numero = getListMarkerText(listStyleType, index);
    return Builder(
      builder: (context) {
        final e = context.encres;
        final style = context.typo.corps.copyWith(
          color: e.rouge,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        );
        if (numero.isNotEmpty) {
          return Text(numero, style: style, textAlign: TextAlign.end);
        }
        return Text(
          listStyleType == 'circle'
              ? '◦'
              : listStyleType == 'square'
              ? '▪'
              : '•',
          style: style,
          textAlign: TextAlign.center,
        );
      },
    );
  }
}

/// Coupon « En bref » découpé en pointillés, avec bouton de copie rapide.
class CouponEnBref extends StatelessWidget {
  const CouponEnBref({super.key, required this.points});

  final List<CelluleTableau> points;

  String get _texteBrut =>
      ['En bref', for (final p in points) '• ${p.texte}'].join('\n');

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    final typo = context.typo;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 22),
      child: CustomPaint(
        foregroundPainter: _BordPointille(color: e.filetMoyen),
        child: Material(
          color: e.papierCreux,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.content_cut, size: 16, color: e.rouge),
                        const SizedBox(width: 6),
                        Text(
                          'EN BREF',
                          style: typo.signe.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ],
                    ),
                    BoutonCopier(
                      texte: _texteBrut,
                      etiquette: 'Copier le résumé En bref',
                      message: 'Résumé «\u00a0En bref\u00a0» copié.',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                for (final (i, p) in points.indexed) ...[
                  if (i > 0) const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 18,
                        child: Text(
                          '•',
                          style: typo.corps.copyWith(
                            color: e.rouge,
                            fontWeight: FontWeight.w700,
                            height: 1.4,
                          ),
                        ),
                      ),
                      Expanded(
                        child: _TexteCellule(
                          cellule: p,
                          style: typo.resume.copyWith(fontSize: 16),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                Divider(height: 1, color: e.filet),
                const SizedBox(height: 8),
                Text(
                  'LE BIEN HEUREUX  ·  À GARDER PRÈS DU TÉLÉPHONE',
                  style: typo.credit.copyWith(
                    fontSize: 10.5,
                    letterSpacing: 0.6,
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

class _BordPointille extends CustomPainter {
  const _BordPointille({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    const tiret = 6.0;
    const vide = 4.0;
    void tracer(Offset a, Offset b) {
      final total = (b - a).distance;
      final dir = (b - a) / total;
      for (var d = 0.0; d < total; d += tiret + vide) {
        final fin = math.min(d + tiret, total);
        canvas.drawLine(a + dir * d, a + dir * fin, paint);
      }
    }

    const m = 0.6;
    final hg = const Offset(m, m);
    final hd = Offset(size.width - m, m);
    final bd = Offset(size.width - m, size.height - m);
    final bg = Offset(m, size.height - m);
    tracer(hg, hd);
    tracer(hd, bd);
    tracer(bd, bg);
    tracer(bg, hg);
  }

  @override
  bool shouldRepaint(_BordPointille avant) => avant.color != color;
}

/// Un bloc de code ou de commande avec défilement horizontal et copie en un geste.
class BlocCode extends StatelessWidget {
  const BlocCode({super.key, required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Material(
        color: e.papierCreux,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: e.rouge, width: 3),
              top: BorderSide(color: e.filet),
              right: BorderSide(color: e.filet),
              bottom: BorderSide(color: e.filet),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: BoutonCopier(
                    texte: code,
                    etiquette: 'Copier le code',
                    message: 'Code copié.',
                  ),
                ),
              ),
              Divider(height: 1, color: e.filet),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(14),
                child: Text(
                  code,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontFamilyFallback: const ['Menlo'],
                    fontSize: 14,
                    height: 1.5,
                    color: e.encre,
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

/// « Copier », puis « Copié » deux secondes.
class BoutonCopier extends StatefulWidget {
  const BoutonCopier({
    super.key,
    required this.texte,
    required this.etiquette,
    required this.message,
  });

  final String texte;
  final String etiquette;
  final String message;

  @override
  State<BoutonCopier> createState() => _BoutonCopierState();
}

class _BoutonCopierState extends State<BoutonCopier> {
  bool _copie = false;
  Timer? _retour;

  @override
  void dispose() {
    _retour?.cancel();
    super.dispose();
  }

  Future<void> _copier() async {
    await Clipboard.setData(ClipboardData(text: widget.texte));
    HapticFeedback.lightImpact();
    _retour?.cancel();
    if (!mounted) return;
    setState(() => _copie = true);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(widget.message),
        duration: const Duration(seconds: 2),
      ),
    );
    _retour = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copie = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    return Semantics(
      button: true,
      label: widget.etiquette,
      child: InkWell(
        onTap: _copier,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _copie ? Icons.check_rounded : Icons.copy_rounded,
                size: 15,
                color: e.rouge,
              ),
              const SizedBox(width: 5),
              Text(
                _copie ? 'Copié' : 'Copier',
                style: context.typo.signe.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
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
