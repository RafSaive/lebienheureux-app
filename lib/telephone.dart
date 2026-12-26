import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:workmanager/workmanager.dart';

import 'avis/avertisseur.dart';
import 'avis/en_fond.dart';
import 'ecoute/ecran_verrouille.dart';
import 'ecoute/lecteur.dart';
import 'ecoute/moteur_telephone.dart';
import 'ecoute/moteur_vocal.dart';
import 'ecoute/texte_a_dire.dart';
import 'services/lexique.dart';
import 'state/reglages.dart';

/// Tout ce que l'app emprunte au téléphone : fichiers, son, notifications,
/// heure. Les tests y mettent des doublures.
class Telephone {
  const Telephone({
    required this.dossierSon,
    required this.avertisseur,
    required this.lecteur,
    required this.moteur,
    this.dossier,
    this.ecranVerrouille,
    this.compteur,
    this.lexique,
    this.prononciation = const {},
    this.liaisons = false,
    this.maintenant = DateTime.now,
  });

  /// Où l'app range ses listes d'articles.
  final Directory? dossier;

  /// Où la voix du téléphone fabrique ses fichiers, le temps de l'écoute.
  final Future<Directory> Function() dossierSon;
  final Avertisseur avertisseur;
  final Lecteur Function() lecteur;
  final MoteurVocal Function(Reglages) moteur;
  final EcranVerrouille? ecranVerrouille;

  /// Par où partent les totaux du compteur ; null, rien ne part.
  final http.Client? compteur;
  final Lexique? lexique;
  final Map<String, String> prononciation;

  /// La voix du journal a enregistré ses « Bonjour » et « C'est fini ».
  final bool liaisons;
  final DateTime Function() maintenant;

  /// Une version de développement ne gonfle pas les chiffres du journal, sauf
  /// si on le demande : `flutter run --dart-define=COMPTER=true`.
  static const _compte = bool.fromEnvironment(
    'COMPTER',
    defaultValue: kReleaseMode,
  );

  static Future<Telephone> ouvrir() async {
    final (dossier, lexique, prononciation, sons, ecran, _) = await (
      dossierDeLApp(),
      Lexique.charger(),
      _prononciation(),
      AssetManifest.loadFromAssetBundle(rootBundle),
      _essayer(EcranVerrouille.creer()),
      _essayer(Workmanager().initialize(verifierEnFond)),
    ).wait;
    return Telephone(
      dossier: dossier,
      dossierSon: getTemporaryDirectory,
      avertisseur: AvertisseurTelephone(),
      lecteur: LecteurJustAudio.new,
      moteur: (r) => MoteurTelephone(choix: () => r.voix),
      ecranVerrouille: ecran,
      compteur: _compte ? http.Client() : null,
      lexique: lexique,
      prononciation: prononciation,
      liaisons: TexteADire.liaisons.every(sons.listAssets().contains),
    );
  }

  static Future<Map<String, String>> _prononciation() async => (jsonDecode(
    await rootBundle.loadString('assets/donnees/prononciation.json'),
  ) as Map).cast<String, String>();

  /// Le journal s'ouvre même si l'écran verrouillé ou la vérification en
  /// arrière-plan ne démarrent pas, ou se font attendre.
  static Future<T?> _essayer<T>(Future<T> f) async {
    try {
      return await f.timeout(const Duration(seconds: 3));
    } on Object catch (e) {
      debugPrint('Service du téléphone indisponible : $e');
      return null;
    }
  }
}
