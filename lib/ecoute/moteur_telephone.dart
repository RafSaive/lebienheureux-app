import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'moteur_vocal.dart';

/// Une voix française installée sur le téléphone.
class VoixTelephone {
  const VoixTelephone({
    required this.id,
    required this.nom,
    required this.langue,
    required this.qualite,
  });

  final String id;
  final String nom;
  final String langue;

  /// 0 = voix de base, 1 = améliorée, 2 = la meilleure proposée par le système.
  final int qualite;

  bool get valable => qualite > 0;

  String get libelle {
    final pays = switch (langue.toLowerCase()) {
      'fr-be' => 'Belgique',
      'fr-ca' => 'Canada',
      'fr-ch' => 'Suisse',
      _ => 'France',
    };
    final niveau = switch (qualite) {
      2 => 'très bonne',
      1 => 'bonne',
      _ => 'voix de base',
    };
    return '$nom, $pays ($niveau)';
  }

  factory VoixTelephone.lire(Map<dynamic, dynamic> v) => VoixTelephone(
    id: v['id'] as String,
    nom: v['nom'] as String,
    langue: v['langue'] as String,
    qualite: v['qualite'] as int,
  );

  /// La meilleure d'abord ; à qualité égale, l'accent d'ici.
  static int comparer(VoixTelephone a, VoixTelephone b) {
    if (a.qualite != b.qualite) return b.qualite - a.qualite;
    int accent(VoixTelephone v) => switch (v.langue.toLowerCase()) {
      'fr-be' => 0,
      'fr-fr' => 1,
      _ => 2,
    };
    final d = accent(a) - accent(b);
    return d != 0 ? d : a.nom.compareTo(b.nom);
  }
}

/// La synthèse vocale du téléphone, avec la meilleure voix française trouvée.
///
/// Le pont natif est à nous (`VoixTelephone.swift`, `VoixTelephone.kt`) : il
/// ne liste que des voix qui fonctionnent sans réseau, pour qu'aucun article
/// écouté ne parte chez un tiers.
class MoteurTelephone implements MoteurVocal {
  MoteurTelephone({this.choix});

  static const canal = MethodChannel('be.lebienheureux/voix');

  /// Identifiant de la voix choisie par le lecteur, relu à chaque préparation.
  final String? Function()? choix;

  VoixTelephone? _voix;
  VoixTelephone? get voix => _voix;

  @override
  String get nom => _voix?.libelle ?? 'Voix du téléphone';

  static Future<List<VoixTelephone>> voixDisponibles() async {
    try {
      final liste = await canal.invokeListMethod<Map<dynamic, dynamic>>('voix');
      return [for (final v in liste ?? const []) VoixTelephone.lire(v)]
        ..sort(VoixTelephone.comparer);
    } on PlatformException catch (e) {
      debugPrint('Voix du téléphone illisibles : $e');
      return const [];
    } on MissingPluginException {
      return const [];
    }
  }

  @override
  Future<bool> preparer() async {
    final voix = await voixDisponibles();
    final voulue = choix?.call();
    _voix = voix.where((v) => v.id == voulue).firstOrNull ?? voix.firstOrNull;
    return _voix != null;
  }

  @override
  Future<String> dire(
    String texte, {
    required String dossier,
    required String nom,
  }) async {
    final suffixe = defaultTargetPlatform == TargetPlatform.iOS ? 'caf' : 'wav';
    final chemin = '$dossier/$nom.$suffixe';
    try {
      await canal.invokeMethod<void>('dire', {
        'texte': texte,
        'voix': _voix?.id,
        'chemin': chemin,
      });
    } on PlatformException catch (e) {
      debugPrint('Synthèse vocale : $e');
      throw const VoixIndisponible(
        'Votre téléphone n’a pas réussi à lire ce passage.',
      );
    }
    if (!File(chemin).existsSync()) {
      throw const VoixIndisponible('La voix du téléphone n’a rien produit.');
    }
    return chemin;
  }

  @override
  Future<void> arreter() async {
    try {
      await canal.invokeMethod<void>('arreter');
    } on MissingPluginException {
      // Tests et plateformes sans pont natif.
    }
  }
}
