import MessageUI
import SwiftUI
import UniformTypeIdentifiers
import WebKit

/// « Arnaque ou pas ? », dans le menu Partager de l'iPhone : un message ou une
/// capture passe sous la loupe, par-dessus l'app en cours. C'est la même page
/// que dans l'app (`assets/loupe/loupe.html`).
final class LoupeController: UIViewController {
  override func viewDidLoad() {
    super.viewDidLoad()
    let elements = extensionContext?.inputItems as? [NSExtensionItem] ?? []
    let texte = elements.compactMap(\.attributedContentText?.string).joined(separator: "\n")
    let pieces = elements.flatMap { $0.attachments ?? [] }
    let feuille = UIHostingController(
      rootView: LoupeView(lire: { await Self.lire(pieces, texte: texte) }) { [weak self] in
        self?.extensionContext?.completeRequest(returningItems: nil)
      })
    addChild(feuille)
    feuille.view.frame = view.bounds
    feuille.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    view.addSubview(feuille.view)
    feuille.didMove(toParent: self)
  }

  /// Ce que l'autre app a tendu, dans les mots de la page : `texte`, `html`,
  /// ou `image` avec ses `lignes` et ses `codes`.
  static func lire(_ pieces: [NSItemProvider], texte: String) async -> [String: Any] {
    let image = UTType.image.identifier
    if let piece = pieces.first(where: { $0.hasItemConformingToTypeIdentifier(image) }) {
      return await lireImage(piece) ?? [:]
    }
    var tout: [String: Any] = [:]
    for piece in pieces {
      if let html = await donnees(piece, .html).flatMap({ String(data: $0, encoding: .utf8) }) {
        tout["html"] = html
      }
      if let mots = await mots(piece) { tout["texte"] = mots }
    }
    if tout.isEmpty, !texte.isEmpty { tout["texte"] = texte }
    return tout
  }

  /// La photo prêtée ne vit que le temps de l'appel : elle se lit aussitôt.
  private static func lireImage(_ piece: NSItemProvider) async -> [String: Any]? {
    await withCheckedContinuation { suite in
      piece.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { prete, _ in
        guard let image = prete.flatMap({ LectureImage.ouvrir($0) }) else {
          return suite.resume(returning: nil)
        }
        var lu = LectureImage.lire(image)
        lu["image"] = LectureImage.adresse(image)
        suite.resume(returning: lu)
      }
    }
  }

  private static func donnees(_ piece: NSItemProvider, _ type: UTType) async -> Data? {
    guard piece.hasItemConformingToTypeIdentifier(type.identifier) else { return nil }
    return await withCheckedContinuation { suite in
      piece.loadDataRepresentation(forTypeIdentifier: type.identifier) { octets, _ in
        suite.resume(returning: octets)
      }
    }
  }

  /// Un texte, ou l'adresse d'une page.
  private static func mots(_ piece: NSItemProvider) async -> String? {
    if piece.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
      return await withCheckedContinuation { suite in
        _ = piece.loadObject(ofClass: URL.self) { url, _ in
          suite.resume(returning: url.flatMap { $0.isFileURL ? nil : $0.absoluteString })
        }
      }
    }
    guard piece.canLoadObject(ofClass: String.self) else { return nil }
    return await withCheckedContinuation { suite in
      _ = piece.loadObject(ofClass: String.self) { texte, _ in suite.resume(returning: texte) }
    }
  }
}

struct LoupeView: View {
  let lire: () async -> [String: Any]
  let fermer: () -> Void

  @Environment(\.colorScheme) var lumiere
  @State var copie: String?

  var body: some View {
    NavigationStack {
      PageLoupe(lire: lire, nuit: lumiere == .dark) { copie = $0 }
        .ignoresSafeArea(edges: .bottom)
        .background(Journal.papier.ignoresSafeArea())
        .navigationTitle("Le Labo")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .confirmationAction) { Button("Terminé", action: fermer) }
        }
    }
    .tint(Journal.rouge)
    // Depuis le menu Partager, iOS interdit d'appeler ou d'ouvrir Safari.
    .alert("Copié", isPresented: Binding(get: { copie != nil }, set: { if !$0 { copie = nil } })) {
      Button("D’accord", role: .cancel) {}
    } message: {
      Text(copie ?? "")
    }
  }
}

/// La page, et le fil par lequel elle parle (`loupe/app.js`).
struct PageLoupe: UIViewRepresentable {
  let lire: () async -> [String: Any]
  let nuit: Bool
  let copier: (String) -> Void

  func makeCoordinator() -> Fil { Fil(self) }

  func makeUIView(context: Context) -> WKWebView {
    let reglages = WKWebViewConfiguration()
    reglages.userContentController.add(context.coordinator, name: "Loupe")
    reglages.userContentController.addUserScript(
      WKUserScript(
        source: "window.Loupe = window.webkit.messageHandlers.Loupe;"
          + "window.LOUPE_PARTAGE = 1;",
        injectionTime: .atDocumentStart, forMainFrameOnly: true))
    let page = WKWebView(frame: .zero, configuration: reglages)
    page.isOpaque = false
    page.backgroundColor = .clear
    // Montrée une fois aux couleurs du jour ou de la nuit.
    page.alpha = 0
    page.navigationDelegate = context.coordinator
    if let fichier = Bundle(for: Fil.self).url(forResource: "loupe", withExtension: "html") {
      page.loadFileURL(fichier, allowingReadAccessTo: fichier)
    }
    context.coordinator.page = page
    return page
  }

  func updateUIView(_ page: WKWebView, context: Context) {
    context.coordinator.loupe = self
    context.coordinator.teindre()
  }

  static func dismantleUIView(_ page: WKWebView, coordinator: Fil) {
    page.configuration.userContentController.removeScriptMessageHandler(forName: "Loupe")
  }

  @MainActor
  final class Fil: NSObject, WKScriptMessageHandler, WKNavigationDelegate,
    MFMailComposeViewControllerDelegate
  {
    var loupe: PageLoupe
    weak var page: WKWebView?
    private var prete = false

    init(_ loupe: PageLoupe) { self.loupe = loupe }

    func userContentController(
      _ controleur: WKUserContentController, didReceive message: WKScriptMessage
    ) {
      guard let texte = message.body as? String,
        let demande = try? JSONSerialization.jsonObject(with: Data(texte.utf8)) as? [String: Any]
      else { return }
      switch demande["quoi"] as? String {
      case "pret":
        prete = true
        teindre()
        Task { dire("recevoir", await loupe.lire()) }
      case "partager":
        partager(demande["texte"] as? String ?? "")
      case "signaler":
        signaler(demande)
      case "ouvrir":
        copier(demande["url"] as? String ?? "")
      default:
        break
      }
    }

    /// La page ne va nulle part.
    func webView(
      _ page: WKWebView, decidePolicyFor action: WKNavigationAction
    ) async -> WKNavigationActionPolicy {
      action.request.url?.isFileURL == true ? .allow : .cancel
    }

    func teindre() {
      guard prete else { return }
      let corps = UIFont.preferredFont(forTextStyle: .body).pointSize / 17
      dire(
        "theme",
        [
          "nuit": loupe.nuit, "echelle": min(max(corps, 1), 2),
          "encres": loupe.nuit
            ? [
              "papier": "#1b1916", "carte": "#2a2722", "encre": "#f7f1e5", "doux": "#ddd4c3",
              "pale": "#ada595", "rouge": "#f0a08f", "ocre": "#e0a526", "filet": "#454037",
            ]
            : [
              "papier": "#faf8f3", "carte": "#ffffff", "encre": "#101828", "doux": "#1e2939",
              "pale": "#5f6675", "rouge": "#a70003", "ocre": "#8a5a00", "filet": "#d1d5dc",
            ],
        ])
    }

    private func dire(_ quoi: String, _ valeur: [String: Any]) {
      // Le JSON voyage en argument : rien de ce qu'il contient ne s'exécute.
      page?.callAsyncJavaScript(
        "window.loupeApp[quoi](valeur)", arguments: ["quoi": quoi, "valeur": valeur],
        in: nil, in: .page
      ) { [weak page] _ in page?.alpha = 1 }
    }

    private func partager(_ texte: String) {
      let feuille = UIActivityViewController(activityItems: [texte], applicationActivities: nil)
      feuille.popoverPresentationController?.sourceView = page
      montrer(feuille)
    }

    /// L'e-mail à Safeonweb, avec la capture : le lecteur appuie lui-même sur
    /// « Envoyer ». Sans compte dans l'app Mail, l'adresse se copie.
    private func signaler(_ demande: [String: Any]) {
      let adresse = demande["a"] as? String ?? ""
      guard MFMailComposeViewController.canSendMail() else { return copier(adresse) }
      let feuille = MFMailComposeViewController()
      feuille.mailComposeDelegate = self
      feuille.setToRecipients([adresse])
      feuille.setSubject(demande["objet"] as? String ?? "")
      feuille.setMessageBody(demande["texte"] as? String ?? "", isHTML: false)
      if let image = demande["image"] as? String, let virgule = image.firstIndex(of: ","),
        let octets = Data(base64Encoded: String(image[image.index(after: virgule)...]))
      {
        let type = image.hasPrefix("data:image/png") ? "png" : "jpeg"
        feuille.addAttachmentData(
          octets, mimeType: "image/\(type)", fileName: "message-suspect.\(type)")
      }
      montrer(feuille)
    }

    nonisolated func mailComposeController(
      _ feuille: MFMailComposeViewController, didFinishWith issue: MFMailComposeResult,
      error: Error?
    ) {
      Task { @MainActor in feuille.dismiss(animated: true) }
    }

    private func montrer(_ feuille: UIViewController) {
      var ecran = page?.window?.rootViewController
      while let dessus = ecran?.presentedViewController { ecran = dessus }
      ecran?.present(feuille, animated: true)
    }

    private func copier(_ adresse: String) {
      let net = adresse.replacingOccurrences(of: "^(tel|mailto):", with: "", options: .regularExpression)
      UIPasteboard.general.string = net
      loupe.copier(net)
    }
  }
}
