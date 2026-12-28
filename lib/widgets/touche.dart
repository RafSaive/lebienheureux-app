import 'package:flutter/material.dart';

/// Une zone qu'on touche : un seul élément pour les lecteurs d'écran, annoncé
/// comme un bouton. [InkWell] seul est lu comme du texte.
class Touche extends StatelessWidget {
  const Touche({
    super.key,
    required this.onTap,
    required this.child,
    this.choisie,
    this.etiquette,
    this.splashColor,
    this.highlightColor,
  });

  final VoidCallback? onTap;
  final Widget child;

  /// Pour un choix parmi plusieurs : celui-ci est-il pris ?
  final bool? choisie;

  /// Ce que dit le lecteur d'écran quand le texte affiché ne suffit pas.
  final String? etiquette;

  final Color? splashColor;
  final Color? highlightColor;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: onTap != null,
      selected: choisie,
      label: etiquette,
      child: InkWell(
        onTap: onTap,
        splashColor: splashColor,
        highlightColor: highlightColor,
        child: etiquette == null ? child : ExcludeSemantics(child: child),
      ),
    ),
  );
}
