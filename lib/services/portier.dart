import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../avis/avertisseur.dart';
import 'petits_widgets.dart';

/// Ce qui fait entrer dans l'app autrement que par son icône.
sealed class Entree {
  const Entree();
}

/// Une notification, un widget, ou un lien du journal touché ailleurs.
class EntreeLien extends Entree {
  const EntreeLien(this.uri, {this.par = 'lien'});
  final Uri uri;

  /// `notification`, `widget` ou `lien`.
  final String par;
}

/// « Partager » depuis une autre app (Android) : un texte ou une image.
class EntreeTexte extends Entree {
  const EntreeTexte(this.texte, {this.loupe = false});
  final String texte;

  /// Entré par « Arnaque ou pas ? », et non par « Nettoyer au Labo ».
  final bool loupe;
}

class EntreeImage extends Entree {
  const EntreeImage(this.chemin, {this.loupe = false});
  final String chemin;
  final bool loupe;
}

/// Reçoit tout ce qui entre et le tend à l'écran d'accueil.
///
/// Sur iPhone, « Partager » ne passe pas par ici : la feuille du journal
/// s'ouvre par-dessus l'app en cours (voir `ios/PartagerLabo` et `ios/PartagerLoupe`).
class Portier {
  Portier(Avertisseur avertisseur, void Function(Entree) surEntree)
    : _avertisseur = avertisseur,
      _surEntree = surEntree {
    _abonnements = [
      _avertisseur.liens.listen(
        (u) => _surEntree(EntreeLien(u, par: 'notification')),
      ),
      PetitsWidgets.liens.listen((u) {
        if (u != null) _surEntree(EntreeLien(u, par: 'widget'));
      }),
    ];
    canal.setMethodCallHandler((appel) async {
      if (appel.method == 'entree') _tendre(appel.arguments);
    });
    _lancement();
  }

  static const canal = MethodChannel('be.lebienheureux/entree');

  final Avertisseur _avertisseur;
  final void Function(Entree) _surEntree;
  late final List<StreamSubscription<Object?>> _abonnements;

  /// L'entrée qui a lancé l'app, s'il y en a une.
  Future<void> _lancement() async {
    if (await _notification() case final uri?) {
      return _surEntree(EntreeLien(uri, par: 'notification'));
    }
    if (await PetitsWidgets.lienDeLancement() case final uri?) {
      return _surEntree(EntreeLien(uri, par: 'widget'));
    }
    try {
      _tendre(await canal.invokeMethod<Object?>('lancement'));
    } on MissingPluginException {
      // iPhone et tests.
    }
  }

  /// Des notifications en panne ne ferment pas la porte aux widgets ni au menu
  /// Partager.
  Future<Uri?> _notification() async {
    try {
      return await _avertisseur.lienDeLancement();
    } on Object catch (e) {
      debugPrint('Notification de lancement illisible : $e');
      return null;
    }
  }

  void _tendre(Object? recu) {
    if (recu is! Map) return;
    final loupe = recu['outil'] == 'loupe';
    final entree = switch (recu) {
      {'lien': final String l} when Uri.tryParse(l) != null => EntreeLien(
        Uri.parse(l),
      ),
      {'texte': final String t} => EntreeTexte(t, loupe: loupe),
      {'image': final String c} => EntreeImage(c, loupe: loupe),
      _ => null,
    };
    if (entree != null) _surEntree(entree);
  }

  void fermer() {
    canal.setMethodCallHandler(null);
    for (final a in _abonnements) {
      a.cancel();
    }
  }
}
