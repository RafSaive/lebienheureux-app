import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/article.dart';
import '../theme.dart';
import '../util/dates.dart';
import 'image_fondue.dart';
import 'photo_locale.dart';
import 'touche.dart';

/// Petite pastille rouge du journal : « NOUVEAU · 18 H 27 », « NOUVEL ÉPISODE ».
class PastilleRouge extends StatelessWidget {
  const PastilleRouge(this.texte, {super.key});

  final String texte;

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: e.rouge,
        borderRadius: BorderRadius.circular(2),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
        child: Text(
          texte,
          style: context.typo.signe.copyWith(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
            color: e.papier,
          ),
        ),
      ),
    );
  }
}

/// « 🛰️ ACTUALITÉS • 25 OCTOBRE 2026 »
class Signe extends StatelessWidget {
  const Signe({
    super.key,
    required this.article,
    this.color,
    this.pastille,
    this.pale = false,
  });

  final Article article;
  final Color? color;

  /// Pastille placée devant la rubrique (« NOUVEAU · 18 H 27 » ou « NOUVEAU »).
  final String? pastille;

  /// Article déjà lu : teinte adoucie et repère discret.
  final bool pale;

  @override
  Widget build(BuildContext context) {
    final couleur = color ?? (pale ? context.encres.encrePale : null);
    final style = context.typo.signe.copyWith(color: couleur);
    final texte = Text.rich(
      TextSpan(
        style: style,
        children: [
          if (article.mark.isNotEmpty)
            TextSpan(
              text: '${article.mark} ',
              style: const TextStyle(fontSize: 11),
            ),
          if (article.rubrique != null) ...[
            TextSpan(text: article.rubrique!.toUpperCase()),
            const TextSpan(text: '  •  '),
          ],
          TextSpan(text: signeDate(article.date)),
          if (pale) const TextSpan(text: '  •  LU'),
        ],
      ),
    );
    if (pastille == null) return texte;
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [PastilleRouge(pastille!), texte],
    );
  }
}

/// En-tête de bloc souligné de noir : « BIEN EXPLIQUÉ ……… TOUT VOIR › »
class Etiquette extends StatelessWidget {
  const Etiquette({
    super.key,
    required this.label,
    this.onToutVoir,
    this.action = 'TOUT VOIR ›',
  });

  final String label;
  final VoidCallback? onToutVoir;
  final String action;

  @override
  Widget build(BuildContext context) {
    final grand = MediaQuery.textScalerOf(context).scale(10) > 12;
    final titre = Text(label.toUpperCase(), style: context.typo.etiquette);
    final lien = onToutVoir == null
        ? null
        : Touche(
            onTap: onToutVoir,
            child: Text(
              action,
              style: context.typo.etiquette.copyWith(fontSize: 12),
            ),
          );
    return Container(
      margin: const EdgeInsets.only(top: 28, bottom: 14),
      padding: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.encres.encre)),
      ),
      child: grand && lien != null
          ? Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 12,
              runSpacing: 4,
              children: [titre, lien],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: titre),
                if (lien != null) ...[const SizedBox(width: 8), lien],
              ],
            ),
    );
  }
}

/// Image d'article au format 3:2 du site. La place est réservée avant le
/// chargement (pas de saut de mise en page) et l'image est décodée à la
/// taille affichée, pour un défilement fluide. Elle arrive en fondu.
class ArticleImage extends StatelessWidget {
  const ArticleImage({
    super.key,
    required this.url,
    this.semanticLabel = '',
    this.format = 3 / 2,
    this.secours,
  });

  final String? url;
  final String semanticLabel;
  final double format;

  /// La vignette déjà vue dans la liste : là tout de suite, elle attend la
  /// grande photo, et la remplace si le réseau manque.
  final String? secours;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: format,
    child: ColoredBox(
      color: context.encres.papierCreux,
      child: url == null
          ? null
          : LayoutBuilder(
              builder: (context, c) => Stack(
                fit: StackFit.expand,
                children: [
                  if (secours != null && secours != url)
                    PhotoLocale(url: secours!),
                  ImageFondue(
                    key: ValueKey(url),
                    image: ResizeImage.resizeIfNeeded(
                      (c.maxWidth * MediaQuery.devicePixelRatioOf(context))
                          .round(),
                      null,
                      CachedNetworkImageProvider(url!),
                    ),
                    semanticLabel: semanticLabel,
                  ),
                ],
              ),
            ),
    ),
  );
}

/// Fine ligne grise entre deux articles.
class Filet extends StatelessWidget {
  const Filet({super.key, this.color, this.margin = 14});

  final Color? color;
  final double margin;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: margin),
    child: Divider(color: color ?? context.encres.filet, height: 1),
  );
}

/// Message centré avec le capybara (liste vide, hors-ligne, erreur…).
class CapybaraMessage extends StatelessWidget {
  const CapybaraMessage({
    super.key,
    required this.title,
    this.text,
    this.action,
    this.onAction,
  });

  final String title;
  final String? text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 48, 32, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset('assets/brand/capybara.png', width: 96, height: 96),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.typo.titreCarte.copyWith(fontSize: 22),
          ),
          if (text != null) ...[
            const SizedBox(height: 8),
            Text(
              text!,
              textAlign: TextAlign.center,
              style: context.typo.resume.copyWith(
                color: context.encres.encreDoux,
              ),
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: 20),
            OutlinedButton(
              onPressed: onAction,
              style: journalButtonStyle(context),
              child: Text(action!.toUpperCase()),
            ),
          ],
        ],
      ),
    );
  }
}

/// Bouton encadré de rouge, comme « ÉCOUTER L'ARTICLE » sur le site.
ButtonStyle journalButtonStyle(BuildContext context) =>
    OutlinedButton.styleFrom(
      foregroundColor: context.encres.rouge,
      side: BorderSide(color: context.encres.rouge),
      shape: const RoundedRectangleBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      textStyle: const TextStyle(
        fontFamily: Fonts.sans,
        fontWeight: FontWeight.w700,
        fontSize: 12,
        letterSpacing: 0.6,
      ),
    );
