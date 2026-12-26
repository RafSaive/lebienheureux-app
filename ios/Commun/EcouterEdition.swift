import AppIntents

/// « Écouter l'édition », sans ouvrir l'app : par Siri, par un raccourci, ou
/// par le bouton du widget, à l'écran d'accueil comme dans la voiture.
///
/// Le widget et l'app partagent ce fichier ; iOS exécute toujours l'intention
/// dans l'app, qui a le son.
@available(iOS 17.0, *)
struct EcouterEdition: AudioPlaybackIntent {
  static let title: LocalizedStringResource = "Écouter l’édition"
  static let description = IntentDescription(
    "Estelle présente le journal du jour, sujet après sujet. Elle reprend là où vous l’aviez laissée."
  )

  /// Posé par l'app à son lancement (`AppDelegate`) ; rend faux s'il n'y a rien
  /// à écouter.
  @MainActor static var lancer: (() async -> Bool)?

  struct RienAEcouter: Error, CustomLocalizedStringResourceConvertible {
    var localizedStringResource: LocalizedStringResource {
      "Le journal ne répond pas. Vérifiez votre connexion, puis réessayez."
    }
  }

  @MainActor
  func perform() async throws -> some IntentResult {
    guard let lancer = Self.lancer, await lancer() else { throw RienAEcouter() }
    return .result()
  }
}
