import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:shared_preferences/shared_preferences.dart';

/// Quand passer à l'édition de nuit (brun foncé, encre claire). Éteinte tant
/// que le lecteur ne l'a pas choisie.
enum EditionDeNuit {
  jamais('Jamais'),

  /// Le soir, et quand le téléphone est en mode sombre.
  auto('Le soir, et quand le téléphone est en mode sombre'),
  telephone('Comme le téléphone'),
  toujours('Toujours');

  const EditionDeNuit(this.libelle);
  final String libelle;
}

/// Quand télécharger le journal du jour pour le lire sans réseau.
enum Emporter {
  wifi('En Wi-Fi seulement'),
  toujours('Aussi avec les données mobiles'),
  jamais('Jamais');

  const Emporter(this.libelle);
  final String libelle;
}

/// Les notifications que l'app sait envoyer. Toutes éteintes au départ.
enum Avis { reveil, echeances, dossiers, failles, publications }

/// Réglages mémorisés sur l'appareil, et seulement là.
class Reglages extends ChangeNotifier {
  Reglages(this._prefs);

  final SharedPreferences _prefs;

  static const scales = [0.9, 1.0, 1.15, 1.3];

  /// Agrandissement appliqué à toute l'app en grand confort.
  static const echelleConfort = 1.25;

  // ---- Lecture

  /// Multiplie la taille de texte réglée sur le téléphone.
  double get textScale => _prefs.getDouble('text_scale') ?? 1.0;
  Future<void> setTextScale(double v) =>
      _ecrire(() => _prefs.setDouble('text_scale', v));

  /// Grands caractères, gros boutons, trois entrées, l'écoute d'abord.
  bool get grandConfort => _prefs.getBool('grand_confort') ?? false;
  Future<void> setGrandConfort(bool v) =>
      _ecrire(() => _prefs.setBool('grand_confort', v));

  EditionDeNuit get nuit =>
      _enum(EditionDeNuit.values, 'edition_nuit') ?? EditionDeNuit.jamais;
  Future<void> setNuit(EditionDeNuit v) =>
      _ecrire(() => _prefs.setString('edition_nuit', v.name));

  Emporter get emporter => _enum(Emporter.values, 'emporter') ?? Emporter.wifi;
  Future<void> setEmporter(Emporter v) =>
      _ecrire(() => _prefs.setString('emporter', v.name));

  // ---- Premier lancement

  bool get accueilFait => _prefs.getBool('accueil_fait') ?? false;
  Future<void> setAccueilFait(bool v) =>
      _ecrire(() => _prefs.setBool('accueil_fait', v));

  // ---- Compteur

  /// Ajouter ses lectures aux totaux du journal (voir `Compteur`).
  bool get compter => _prefs.getBool('compter') ?? true;
  Future<void> setCompter(bool v) =>
      _ecrire(() => _prefs.setBool('compter', v));

  // ---- Ce qui me concerne

  /// Identifiants des appareils et services cochés (voir `appareils.dart`).
  Set<String> get appareils =>
      (_prefs.getStringList('appareils') ?? const []).toSet();
  Future<void> basculerAppareil(String id) {
    final choix = appareils;
    if (!choix.remove(id)) choix.add(id);
    return _ecrire(() => _prefs.setStringList('appareils', choix.toList()));
  }

  /// Dossiers suivis (numéros de catégorie).
  Set<int> get dossiers => {
    for (final id in _prefs.getStringList('dossiers_suivis') ?? const [])
      ?int.tryParse(id),
  };
  Future<void> basculerDossier(int id) {
    final choix = dossiers;
    if (!choix.remove(id)) choix.add(id);
    return _ecrire(
      () => _prefs.setStringList('dossiers_suivis', [
        for (final d in choix) '$d',
      ]),
    );
  }

  // ---- Trousse de secours

  /// Le proche à appeler avant de payer quoi que ce soit.
  String get procheNom => _prefs.getString('proche_nom') ?? '';
  String get procheNumero => _prefs.getString('proche_numero') ?? '';
  Future<void> setProche(String nom, String numero) => _ecrire(() async {
    await _prefs.setString('proche_nom', nom.trim());
    await _prefs.setString('proche_numero', numero.trim());
  });

  // ---- Écoute

  double get vitesse => _prefs.getDouble('ecoute_vitesse') ?? 1.0;
  Future<void> setVitesse(double v) =>
      _ecrire(() => _prefs.setDouble('ecoute_vitesse', v));

  /// La voix du téléphone remplace d'office celle du journal quand un article
  /// n'a pas encore été enregistré : « Écouter » lit toujours. Éteint, l'app
  /// demande d'abord.
  bool get voixSecours => _prefs.getBool('ecoute_secours') ?? true;
  Future<void> setVoixSecours(bool v) =>
      _ecrire(() => _prefs.setBool('ecoute_secours', v));

  /// Voix choisie par le lecteur ; null = la meilleure trouvée.
  String? get voix => _prefs.getString('ecoute_voix');
  Future<void> setVoix(String? v) => _ecrire(
    () => v == null
        ? _prefs.remove('ecoute_voix')
        : _prefs.setString('ecoute_voix', v),
  );

  // ---- Notifications

  bool avis(Avis a) => _prefs.getBool('avis_${a.name}') ?? false;
  bool get auMoinsUnAvis => Avis.values.any(avis);
  Future<void> setAvis(Avis a, bool v) =>
      _ecrire(() => _prefs.setBool('avis_${a.name}', v));

  Future<void> _ecrire(Future<void> Function() f) async {
    final fini = f();
    notifyListeners();
    await fini;
  }

  T? _enum<T extends Enum>(List<T> valeurs, String cle) {
    final nom = _prefs.getString(cle);
    for (final v in valeurs) {
      if (v.name == nom) return v;
    }
    return null;
  }
}
