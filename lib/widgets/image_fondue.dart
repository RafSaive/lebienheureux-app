import 'package:flutter/material.dart';

/// Une image qui se révèle en fondu, comme une photo dans son bain.
///
/// Le fondu ne se joue qu'à l'arrivée : une image déjà en mémoire, retrouvée en
/// remontant la page, est là tout de suite. Il disparaît quand le téléphone
/// demande de réduire les animations.
class ImageFondue extends StatefulWidget {
  const ImageFondue({
    super.key,
    required this.image,
    this.fit = BoxFit.cover,
    this.semanticLabel,
    this.excludeFromSemantics = false,
    this.siPanne,
  });

  final ImageProvider image;
  final BoxFit fit;
  final String? semanticLabel;
  final bool excludeFromSemantics;

  /// Ce qui s'affiche quand l'image n'arrive pas.
  final WidgetBuilder? siPanne;

  static const duree = Duration(milliseconds: 420);

  @override
  State<ImageFondue> createState() => _ImageFondueState();
}

class _ImageFondueState extends State<ImageFondue> {
  /// Une fois montrée, l'image reste : quand l'écran change de taille, elle se
  /// recharge plus finement sans repasser par le vide.
  bool _montree = false;

  @override
  Widget build(BuildContext context) => Image(
    image: widget.image,
    fit: widget.fit,
    semanticLabel: widget.semanticLabel,
    excludeFromSemantics: widget.excludeFromSemantics,
    gaplessPlayback: true,
    frameBuilder: (context, child, vue, _) {
      // Une image déjà en mémoire arrive dès la première construction : elle
      // part donc opaque, sans fondu.
      if (vue != null) _montree = true;
      return AnimatedOpacity(
        opacity: _montree ? 1 : 0,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : ImageFondue.duree,
        curve: Curves.easeOut,
        child: child,
      );
    },
    errorBuilder: (context, _, _) =>
        widget.siPanne?.call(context) ?? const SizedBox.shrink(),
  );
}
