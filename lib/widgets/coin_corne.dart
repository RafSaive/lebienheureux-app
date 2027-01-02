import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/favorites_controller.dart';
import '../theme.dart';

/// Le signet est l'unique commande. Le coin est imprimé sur la photo ou le papier.
class CoinCorne extends StatelessWidget {
  const CoinCorne({
    super.key,
    required this.id,
    required this.child,
    this.taille = 22,
  });
  final int id;
  final Widget child;
  final double taille;

  @override
  Widget build(BuildContext context) {
    final garde = context.select<FavoritesController?, bool>(
      (f) => f?.contains(id) ?? false,
    );
    return Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        if (garde)
          Positioned(
            top: 0,
            right: 0,
            child: IgnorePointer(
              child: Semantics(
                label: 'Dans Mes favoris',
                child: Coin(taille: taille),
              ),
            ),
          ),
      ],
    );
  }
}

class Coin extends StatelessWidget {
  const Coin({super.key, required this.taille});
  final double taille;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: taille,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: [context.encres.rouge, context.encres.papier],
          stops: const [.5, .5],
        ),
      ),
    ),
  );
}
