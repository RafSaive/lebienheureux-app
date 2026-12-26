import 'package:flutter/services.dart';

import 'ecran_verrouille.dart';

/// Ce que l'iPhone demande sans ouvrir l'app : Siri, un raccourci, le widget ou
/// l'écran CarPlay (`ios/Runner/Voiture.swift`). Android Auto, lui, parle
/// directement à [EcranVerrouille].
abstract final class Voiture {
  static const canal = MethodChannel('be.lebienheureux/voiture');

  static void brancher(EcranVerrouille ecran) =>
      canal.setMethodCallHandler((appel) async {
        switch (appel.method) {
          case 'ecouter':
            await ecran.play();
          case 'lire':
            await ecran.playFromMediaId('${appel.arguments}');
          case 'lignes':
            return [
              for (final parent in ['root', EcranVerrouille.articles])
                for (final l in await ecran.getChildren(parent))
                  if (l.playable ?? true)
                    {'id': l.id, 'titre': l.title, 'texte': ?l.album},
            ];
          default:
            throw MissingPluginException();
        }
        return ecran.controleur?.active ?? false;
      });
}
