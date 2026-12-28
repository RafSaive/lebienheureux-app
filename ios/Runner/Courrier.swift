import Flutter
import MessageUI
import UniformTypeIdentifiers

/// Ouvre la feuille d'e-mail du système, déjà remplie
/// (`lib/services/courrier.dart`). C'est le lecteur qui appuie sur « Envoyer ».
final class Courrier: NSObject, MFMailComposeViewControllerDelegate {
  static func enregistrer(_ messager: FlutterBinaryMessenger) {
    let pont = Courrier()
    let canal = FlutterMethodChannel(name: "be.lebienheureux/courrier", binaryMessenger: messager)
    canal.setMethodCallHandler { appel, resultat in
      guard appel.method == "composer" else {
        resultat(FlutterMethodNotImplemented)
        return
      }
      resultat(pont.composer(appel.arguments as? [String: Any] ?? [:]))
    }
  }

  /// Faux sans compte dans l'app Mail : le côté Dart essaie alors `mailto:`,
  /// que Gmail ou une autre messagerie peut reprendre.
  private func composer(_ demande: [String: Any]) -> Bool {
    guard MFMailComposeViewController.canSendMail(),
      let ecran = Self.ecranVisible()
    else { return false }

    let feuille = MFMailComposeViewController()
    feuille.mailComposeDelegate = self
    feuille.setToRecipients([demande["a"] as? String].compactMap { $0 })
    feuille.setSubject(demande["sujet"] as? String ?? "")
    feuille.setMessageBody(demande["texte"] as? String ?? "", isHTML: false)
    if let chemin = demande["piece"] as? String {
      let fichier = URL(fileURLWithPath: chemin)
      if let octets = try? Data(contentsOf: fichier) {
        let type = UTType(filenameExtension: fichier.pathExtension)?.preferredMIMEType
        feuille.addAttachmentData(
          octets, mimeType: type ?? "image/jpeg",
          fileName: "capture.\(fichier.pathExtension.isEmpty ? "jpg" : fichier.pathExtension)")
      }
    }
    ecran.present(feuille, animated: true)
    return true
  }

  func mailComposeController(
    _ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult,
    error: Error?
  ) {
    controller.dismiss(animated: true)
  }

  private static func ecranVisible() -> UIViewController? {
    let fenetre = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap(\.windows)
      .first(where: \.isKeyWindow)
    var ecran = fenetre?.rootViewController
    while let dessus = ecran?.presentedViewController { ecran = dessus }
    return ecran
  }
}
