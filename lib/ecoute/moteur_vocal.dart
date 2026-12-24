/// Fabrique la voix : un morceau de texte devient un fichier audio.
///
/// Passer par des fichiers donne à toutes les voix (celle du téléphone comme
/// une voix téléchargée) le même lecteur : écran verrouillé, vitesse, article
/// suivant, minuterie.
abstract class MoteurVocal {
  /// Nom montré au lecteur : « Amélie (améliorée) ».
  String get nom;

  /// Prépare la voix. Faux si elle n'est pas utilisable sur ce téléphone.
  Future<bool> preparer();

  /// Écrit [texte] dit à voix haute dans un fichier de [dossier] nommé
  /// [nom], et renvoie son chemin.
  Future<String> dire(
    String texte, {
    required String dossier,
    required String nom,
  });

  Future<void> arreter();
}

class VoixIndisponible implements Exception {
  const VoixIndisponible(this.message);
  final String message;

  @override
  String toString() => message;
}
