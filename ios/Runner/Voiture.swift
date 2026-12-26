import AppIntents
import CarPlay
import Flutter

/// Le pont entre la voiture et l'écoute de l'app (`lib/ecoute/voiture.dart`).
/// Siri, un raccourci ou CarPlay peuvent demander l'édition alors qu'aucune
/// page de l'app n'est ouverte : le moteur du journal démarre alors seul.
@MainActor
enum Voiture {
  private static var canal: FlutterMethodChannel?

  static func enregistrer(_ messager: FlutterBinaryMessenger) {
    canal = FlutterMethodChannel(name: "be.lebienheureux/voiture", binaryMessenger: messager)
  }

  static func demander(_ methode: String, _ argument: String? = nil) async -> Any? {
    // Le premier appel réveille le moteur, qui enregistre ce pont.
    _ = AppDelegate.journal?.moteur
    return await withCheckedContinuation { suite in
      guard let canal else { return suite.resume(returning: nil) }
      canal.invokeMethod(methode, arguments: argument) { suite.resume(returning: $0) }
    }
  }

  /// Reprend l'édition, ou les derniers articles s'il n'y en a pas.
  static func ecouter() async -> Bool { await demander("ecouter") as? Bool ?? false }
}

/// « Dis Siri, écoute Le Bien Heureux ». Ces phrases marchent aussi dans la
/// voiture, et l'action se choisit dans Raccourcis : « Quand CarPlay se
/// connecte, écouter l'édition ».
@available(iOS 17.0, *)
struct RaccourcisDuJournal: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: EcouterEdition(),
      phrases: [
        "Écoute \(.applicationName)",
        "Écouter \(.applicationName)",
        "Lance \(.applicationName)",
        "Lance l’édition de \(.applicationName)",
        "Mets l’édition de \(.applicationName)",
        "Lis-moi \(.applicationName)",
      ],
      shortTitle: "Écouter l’édition",
      systemImageName: "headphones")
  }
}

/// L'écran de l'app dans CarPlay : l'édition d'abord, puis les derniers
/// articles. iOS ne l'appelle que si Apple a accordé le droit
/// `com.apple.developer.carplay-audio` à l'app.
final class VoitureSceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
  private var ecran: CPInterfaceController?

  func templateApplicationScene(
    _ scene: CPTemplateApplicationScene, didConnect ecran: CPInterfaceController
  ) {
    self.ecran = ecran
    let liste = CPListTemplate(title: "Le Bien Heureux", sections: [])
    liste.emptyViewTitleVariants = ["Le journal arrive…"]
    ecran.setRootTemplate(liste, animated: false, completion: nil)
    Task { await remplir(liste) }
  }

  func templateApplicationScene(
    _ scene: CPTemplateApplicationScene, didDisconnectInterfaceController ecran: CPInterfaceController
  ) {
    self.ecran = nil
  }

  private func remplir(_ liste: CPListTemplate) async {
    let lignes = await Voiture.demander("lignes") as? [[String: String]] ?? []
    guard !lignes.isEmpty else {
      liste.emptyViewTitleVariants = ["Pas de réseau pour le moment"]
      return
    }
    let edition = lignes.filter { $0["id"] == "edition" }.map(ligne)
    let articles = lignes.filter { $0["id"] != "edition" }.map(ligne)
    var sections = [CPListSection]()
    if !edition.isEmpty { sections.append(CPListSection(items: edition)) }
    sections.append(
      CPListSection(items: articles, header: "Les derniers articles", sectionIndexTitle: nil))
    liste.updateSections(sections)
  }

  private func ligne(_ contenu: [String: String]) -> CPListItem {
    let article = CPListItem(text: contenu["titre"], detailText: contenu["texte"])
    article.handler = { [weak self] _, fini in
      Task { @MainActor in
        _ = await Voiture.demander("lire", contenu["id"])
        fini()
        guard let ecran = self?.ecran, ecran.topTemplate !== CPNowPlayingTemplate.shared else {
          return
        }
        ecran.pushTemplate(CPNowPlayingTemplate.shared, animated: true, completion: nil)
      }
    }
    return article
  }
}
