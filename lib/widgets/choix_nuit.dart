import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/reglages.dart';
import 'ecran.dart';

/// Quand passer à l'édition de nuit, le même choix au premier lancement et
/// dans les réglages. Le papier change sous les yeux.
class ChoixNuit extends StatelessWidget {
  const ChoixNuit({super.key});

  @override
  Widget build(BuildContext context) {
    final r = context.watch<Reglages>();
    return ChoixUnique(
      valeurs: EditionDeNuit.values,
      choisie: r.nuit,
      libelle: (v) => v.libelle,
      onChoix: r.setNuit,
    );
  }
}
