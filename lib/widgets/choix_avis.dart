import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../avis/avertisseur.dart';
import '../avis/plan.dart';
import '../state/reglages.dart';
import '../theme.dart';
import 'ecran.dart';

/// Les quatre notifications, une par une, chacune expliquée. Le téléphone ne
/// demande l'autorisation qu'au premier interrupteur allumé.
class ChoixAvis extends StatefulWidget {
  const ChoixAvis({super.key});

  @override
  State<ChoixAvis> createState() => _ChoixAvisState();
}

class _ChoixAvisState extends State<ChoixAvis> {
  /// Pourquoi l'interrupteur touché est resté éteint.
  String? _obstacle;

  Future<void> _basculer(Avis a, bool v) async {
    final reglages = context.read<Reglages>();
    final obstacle = v ? await context.read<Avertisseur>().obstacle() : null;
    if (obstacle == null) await reglages.setAvis(a, v);
    if (mounted) setState(() => _obstacle = obstacle);
  }

  @override
  Widget build(BuildContext context) {
    final reglages = context.watch<Reglages>();
    final typo = context.typo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final a in Avis.values)
          if (explicationsAvis[a] case (
            final titre,
            final texte,
            final ex,
          )) ...[
            LigneInterrupteur(
              titre: titre,
              texte: texte,
              valeur: reglages.avis(a),
              onChanged: (v) => _basculer(a, v),
            ),
            if (reglages.avis(a))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _complement(a, reglages) ?? 'Par exemple : $ex',
                  style: typo.note.copyWith(color: context.encres.rouge),
                ),
              ),
            const Divider(),
          ],
        if (_obstacle case final texte?)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Encart(child: Text(texte, style: typo.resume)),
          ),
        const SizedBox(height: 14),
        Text(
          '$regleAvis Votre téléphone fabrique ces notifications lui-même : '
          'aucun serveur, aucun identifiant.',
          style: typo.note,
        ),
      ],
    );
  }

  /// Un interrupteur allumé qui n'a encore rien à surveiller le dit.
  static String? _complement(Avis a, Reglages r) => switch (a) {
    Avis.echeances =>
      'Touchez « Me le rappeler » sous une date de l’onglet « À faire ».',
    Avis.dossiers when r.dossiers.isEmpty =>
      'Il reste à choisir un dossier : touchez « Suivre » dans l’onglet '
          '« Dossiers ».',
    Avis.failles when r.appareils.isEmpty =>
      'Il reste à cocher vos appareils dans l’onglet « À faire ».',
    _ => null,
  };
}
