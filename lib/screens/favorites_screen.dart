import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/favorites_controller.dart';
import '../widgets/ecran.dart';
import '../widgets/en_tete.dart';
import '../widgets/feed_list.dart';
import '../widgets/journal_bits.dart';
import '../widgets/mise_en_page.dart';
import '../widgets/tiles.dart';

/// Articles gardés pour la prochaine pause, lisibles même sans réseau.
class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final items = context.watch<FavoritesController>().items;

    return Ecran(
      titre: 'Mes favoris',
      onglet: 'journal',
      corps: Builder(
        builder: (context) {
          final marge = margeDEnTete(context);
          final lignes = lignesDArticles(
            context,
            items,
            (a) => PhotoTile(article: a, list: items),
            filet: 18,
          );
          return ListView.builder(
            padding: EdgeInsets.fromLTRB(marge, 0, marge, 32),
            itemCount: items.isEmpty ? 2 : lignes.length + 1,
            itemBuilder: (context, i) => i == 0
                ? const EnDeux(debut: [EnTete(), TitrePage('Mes favoris')])
                : items.isEmpty
                ? const EnDeux(
                    debut: [
                      CapybaraMessage(
                        title: 'Rien de côté pour l’instant',
                        text:
                            'Touchez le signet d’un article pour le garder '
                            'pour la prochaine pause. Il restera lisible même '
                            'sans réseau.',
                      ),
                    ],
                  )
                : lignes[i - 1].construire(context),
          );
        },
      ),
    );
  }
}
