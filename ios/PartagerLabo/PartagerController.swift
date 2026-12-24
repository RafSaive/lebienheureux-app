import SwiftUI
import UniformTypeIdentifiers

/// « Nettoyer au Labo », dans le menu Partager de l'iPhone : la feuille
/// s'ouvre par-dessus l'app en cours, sans passer par celle du journal.
final class PartagerController: UIViewController {
  override func viewDidLoad() {
    super.viewDidLoad()
    let partage = Partage()
    let page = UIHostingController(
      rootView: PartagerView(partage: partage) { [weak self] in
        self?.extensionContext?.completeRequest(returningItems: nil)
      })
    addChild(page)
    page.view.frame = view.bounds
    page.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    view.addSubview(page.view)
    page.didMove(toParent: self)

    let elements = extensionContext?.inputItems as? [NSExtensionItem] ?? []
    let texte = elements.compactMap(\.attributedContentText?.string).joined(separator: " ")
    let pieces = elements.flatMap { $0.attachments ?? [] }
    Task { await partage.lire(pieces, texte: texte) }
  }
}

/// Ce que l'autre app a tendu, une fois nettoyé.
@MainActor
final class Partage: ObservableObject {
  enum Etat {
    case lecture
    case lien(LienNettoye)
    case photo(PhotoPropre)
    case rien(String)
  }

  @Published var etat = Etat.lecture
  @Published var demande = false
  @Published var erreur: String?

  func lire(_ pieces: [NSItemProvider], texte: String) async {
    let image = UTType.image.identifier
    if let piece = pieces.first(where: { $0.hasItemConformingToTypeIdentifier(image) }) {
      guard let fichier = await Self.fichier(piece) else {
        etat = .rien("Je n’arrive pas à lire cette image.")
        return
      }
      let photo = await Task.detached { retirerLieu(fichier) }.value
      try? FileManager.default.removeItem(at: fichier)
      etat = photo.map(Etat.photo) ?? .rien("Je n’arrive pas à lire cette image.")
      return
    }
    // L'adresse d'une page d'abord, puis un lien glissé dans un texte.
    for piece in pieces {
      if let adresse = await Self.adresse(piece), let lien = nettoyerLien(adresse) {
        etat = .lien(lien)
        return
      }
    }
    for piece in pieces {
      if let mots = await Self.mots(piece), let lien = nettoyerLien(mots) {
        etat = .lien(lien)
        return
      }
    }
    etat = nettoyerLien(texte).map(Etat.lien) ?? .rien("Je ne vois pas de lien là-dedans.")
  }

  /// Suit les renvois d'un lien raccourci sans ouvrir la page d'arrivée.
  func deplier(_ lien: LienNettoye) async {
    demande = true
    erreur = nil
    defer { demande = false }
    let session = URLSession(
      configuration: .ephemeral, delegate: SansRenvoi(), delegateQueue: nil)
    defer { session.finishTasksAndInvalidate() }
    var adresse = lien.propre
    for _ in 0..<6 {
      var requete = URLRequest(url: adresse, timeoutInterval: 10)
      requete.httpMethod = "HEAD"
      guard let (_, reponse) = try? await session.data(for: requete),
        let http = reponse as? HTTPURLResponse
      else {
        erreur = "Pas de réponse. Vérifiez votre connexion."
        return
      }
      guard (300..<400).contains(http.statusCode),
        let suite = http.value(forHTTPHeaderField: "Location"),
        let cible = URL(string: suite, relativeTo: adresse)?.absoluteURL
      else { break }
      adresse = cible
      // Arrivé chez quelqu'un d'autre qu'un raccourcisseur, on s'arrête : le
      // site de destination n'a pas à savoir qu'on regarde.
      if nettoyerLien(cible.absoluteString)?.raccourci != true { break }
    }
    if let trouve = nettoyerLien(adresse.absoluteString), !trouve.raccourci {
      etat = .lien(trouve)
    } else {
      erreur = "Ce service n’a pas voulu dire où mène le lien."
    }
  }

  private final class SansRenvoi: NSObject, URLSessionTaskDelegate {
    func urlSession(
      _ session: URLSession, task: URLSessionTask,
      willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
      completionHandler: @escaping (URLRequest?) -> Void
    ) {
      completionHandler(nil)
    }
  }

  // MARK: Pièces tendues par l'autre app

  /// La photo prêtée ne vit que le temps de l'appel : on la copie aussitôt.
  private static func fichier(_ piece: NSItemProvider) async -> URL? {
    await withCheckedContinuation { suite in
      piece.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { prete, _ in
        guard let prete else { return suite.resume(returning: nil) }
        let copie = FileManager.default.temporaryDirectory
          .appendingPathComponent("\(UUID().uuidString).\(prete.pathExtension)")
        do {
          try FileManager.default.copyItem(at: prete, to: copie)
          suite.resume(returning: copie)
        } catch {
          suite.resume(returning: nil)
        }
      }
    }
  }

  private static func adresse(_ piece: NSItemProvider) async -> String? {
    guard piece.hasItemConformingToTypeIdentifier(UTType.url.identifier) else { return nil }
    return await withCheckedContinuation { suite in
      _ = piece.loadObject(ofClass: URL.self) { url, _ in
        suite.resume(returning: url.flatMap { $0.isFileURL ? nil : $0.absoluteString })
      }
    }
  }

  private static func mots(_ piece: NSItemProvider) async -> String? {
    guard piece.canLoadObject(ofClass: String.self) else { return nil }
    return await withCheckedContinuation { suite in
      _ = piece.loadObject(ofClass: String.self) { texte, _ in suite.resume(returning: texte) }
    }
  }
}
