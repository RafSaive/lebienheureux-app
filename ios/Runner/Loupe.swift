import Flutter
import UIKit

/// Ce que la loupe demande à l'iPhone (`lib/services/loupe.dart`) : le
/// presse-papiers avec ses liens cachés, et la lecture d'une capture.
enum Loupe {
  static func enregistrer(_ messager: FlutterBinaryMessenger) {
    let canal = FlutterMethodChannel(name: "be.lebienheureux/loupe", binaryMessenger: messager)
    canal.setMethodCallHandler { appel, resultat in
      switch appel.method {
      case "coller":
        resultat(contenu(.general))
      case "lire":
        guard let chemin = appel.arguments as? String else { return resultat(nil) }
        DispatchQueue.global(qos: .userInitiated).async {
          let lu = LectureImage.ouvrir(URL(fileURLWithPath: chemin)).map(LectureImage.lire)
          DispatchQueue.main.async { resultat(lu) }
        }
      default:
        resultat(FlutterMethodNotImplemented)
      }
    }
  }

  /// Un e-mail copié dans Mail ou Safari garde ses liens dans sa version HTML,
  /// parfois rangée dans une archive web.
  static func contenu(_ presse: UIPasteboard) -> [String: String] {
    var tout: [String: String] = [:]
    if let texte = presse.string, !texte.isEmpty { tout["texte"] = texte }
    if let octets = presse.data(forPasteboardType: "public.html"),
      let html = String(data: octets, encoding: .utf8)
    {
      tout["html"] = html
    } else if let octets = presse.data(forPasteboardType: "com.apple.webarchive") {
      tout["html"] = html(archive: octets)
    }
    if tout.isEmpty, let image = presse.image?.pngData() {
      let copie = FileManager.default.temporaryDirectory.appendingPathComponent("loupe-collee.png")
      if (try? image.write(to: copie)) != nil { tout["image"] = copie.path }
    }
    return tout
  }

  static func html(archive octets: Data) -> String? {
    let liste = try? PropertyListSerialization.propertyList(from: octets, format: nil)
    let page = (liste as? [String: Any])?["WebMainResource"] as? [String: Any]
    return (page?["WebResourceData"] as? Data).flatMap { String(data: $0, encoding: .utf8) }
  }
}
