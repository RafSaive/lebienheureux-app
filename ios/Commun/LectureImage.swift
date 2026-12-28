import CoreImage
import Foundation
import ImageIO
import UniformTypeIdentifiers
import Vision

/// Lit une capture d'écran sur l'iPhone même, avec la reconnaissance d'Apple :
/// ses lignes, leur place dans l'image, et ses QR codes. Rien n'est envoyé.
///
/// Sans la correction d'Apple, qui remplacerait une fausse adresse par la
/// vraie ; ce qu'il en reste, la page le fait comparer au lecteur.
enum LectureImage {
  /// Le menu Partager d'un iPhone a peu de mémoire : une image plus grande se
  /// réduit avant d'être ouverte.
  static func ouvrir(_ fichier: URL, cote: Int = 2800) -> CGImage? {
    guard let source = CGImageSourceCreateWithURL(fichier as CFURL, nil) else { return nil }
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: cote,
    ]
    return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
  }

  /// `lignes` : `t`, `x0`, `y0`, `x1`, `y1`, en fractions de l'image, depuis
  /// le coin haut gauche. `codes` : ce que disent les QR codes.
  static func lire(_ image: CGImage) -> [String: Any] {
    let texte = VNRecognizeTextRequest()
    texte.recognitionLevel = .accurate
    texte.usesLanguageCorrection = false
    let connues = (try? texte.supportedRecognitionLanguages()) ?? []
    texte.recognitionLanguages = ["fr-FR", "nl-NL", "en-US"].filter(connues.contains)
    try? VNImageRequestHandler(cgImage: image).perform([texte])

    let lignes: [[String: Any]] = (texte.results ?? []).compactMap { vue in
      guard let lu = vue.topCandidates(1).first?.string else { return nil }
      let cadre = vue.boundingBox
      return [
        "t": lu, "x0": Double(cadre.minX), "x1": Double(cadre.maxX),
        "y0": Double(1 - cadre.maxY), "y1": Double(1 - cadre.minY),
      ]
    }
    return ["lignes": lignes, "codes": codes(image)]
  }

  /// Par Core Image : les codes de Vision restent muets dans le simulateur.
  private static func codes(_ image: CGImage) -> [String] {
    let detecteur = CIDetector(
      ofType: CIDetectorTypeQRCode, context: nil,
      options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])
    return (detecteur?.features(in: CIImage(cgImage: image)) ?? [])
      .compactMap { ($0 as? CIQRCodeFeature)?.messageString }
  }

  /// L'image telle que la page la montre.
  static func adresse(_ image: CGImage) -> String? {
    let octets = NSMutableData()
    guard
      let sortie = CGImageDestinationCreateWithData(
        octets, UTType.jpeg.identifier as CFString, 1, nil)
    else { return nil }
    CGImageDestinationAddImage(
      sortie, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
    guard CGImageDestinationFinalize(sortie) else { return nil }
    return "data:image/jpeg;base64," + (octets as Data).base64EncodedString()
  }
}
