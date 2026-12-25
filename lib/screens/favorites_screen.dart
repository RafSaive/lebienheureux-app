import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/favorites_controller.dart';
import '../theme.dart';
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
      appBar: AppBar(
        title: Text('MES FAVORIS', style: context.typo.etiquette),
        shape: Border(bottom: BorderSide(color: context.encres.filet)),
      ),
      body: Cadre(
        child: items.isEmpty
            ? ListView(
                children: const [
                  CapybaraMessage(
                    title: 'Rien de côté pour l’instant',
                    text:
                        'Touchez le signet d’un article pour le garder pour la '
                        'prochaine pause. Il restera lisible même sans réseau.',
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
                    itemCount: lignes.length,
                    itemBuilder: (context, i) => lignes[i].construire(context),
                  );
                },
              ),
      ),
    );
  }
}
