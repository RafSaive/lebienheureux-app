import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/favorites_controller.dart';
import '../widgets/ecran.dart';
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

    return Scaffold(
      appBar: const BarreDeTitre(titre: 'Mes favoris', journal: true),
      body: Cadre(
        child: items.isEmpty
            ? ListView(
                children: [
                  Builder(
                    builder: (context) => Padding(
                      padding: EdgeInsets.fromLTRB(
                        margeDePage(context),
                        16,
                        margeDePage(context),
                        0,
                      ),
                      child: const TitrePage('Mes favoris'),
                    ),
                  ),
                  const EnDeux(
                    debut: [
                      CapybaraMessage(
                        title: 'Rien de côté pour l’instant',
                        text:
                            'Touchez le signet d’un article pour le garder '
                            'pour la prochaine pause. Il restera lisible même '
                            'sans réseau.',
                      ),
                    ],
                  ),
                ],
              )
            : Builder(
                builder: (context) {
                  final marge = margeDePage(context);
                  final lignes = lignesDArticles(
                    context,
                    items,
                    (a) => PhotoTile(article: a, list: items),
                    filet: 18,
                  );
                  return ListView.builder(
                    padding: EdgeInsets.fromLTRB(marge, 16, marge, 32),
                    itemCount: lignes.length + 1,
                    itemBuilder: (context, i) => i == 0
                        ? const TitrePage('Mes favoris')
                        : lignes[i - 1].construire(context),
                  );
                },
              ),
      ),
    );
  }
}
