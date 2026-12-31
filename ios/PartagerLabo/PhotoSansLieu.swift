import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Retire d'une photo le lieu, la date et l'appareil, pour le menu Partager de
// l'iPhone. L'app fait la même chose dans `lib/util/photo_sans_lieu.dart`.

struct PhotoPropre {
  let fichier: URL
  /// L'endroit qui était écrit dans la photo (latitude, longitude).
  var lieu: (Double, Double)?
  var appareil: String?
  var prise: String?
  /// Convertie en JPEG, faute de pouvoir nettoyer l'original sans y toucher.
  var refaite = false

  var constat: String {
    var notes: [String] = []
    if let (latitude, longitude) = lieu {
      notes.append("l’endroit exact (\(degres(latitude)) ; \(degres(longitude)))")
    }
    if prise != nil { notes.append("la date et l’heure") }
    if let appareil { notes.append("l’appareil (\(appareil))") }
    if notes.isEmpty {
      return "Cette photo ne disait ni où, ni quand, ni avec quoi elle a été prise. "
        + "La copie propre est prête quand même."
    }
    return "Cette photo contenait \(notes.joined(separator: ", ")). "
      + (lieu == nil ? "Pas de lieu dedans, c’est déjà ça. " : "")
      + "La copie propre n’en dit plus rien."
  }

  private func degres(_ valeur: Double) -> String {
    String(format: "%.4f", valeur).replacingOccurrences(of: ".", with: ",")
  }
}

/// Écrit une copie propre de `source` dans le dossier temporaire.
func retirerLieu(_ source: URL) -> PhotoPropre? {
  guard let lecture = CGImageSourceCreateWithURL(source as CFURL, nil),
    CGImageSourceGetCount(lecture) > 0,
    let type = CGImageSourceGetType(lecture)
  else { return nil }

  let dossier = FileManager.default.temporaryDirectory
    .appendingPathComponent(UUID().uuidString, isDirectory: true)
  try? FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
  let trouve = Notes(lecture)

  // Sans toucher à l'image : seules les notes sont réécrites.
  let extensionFichier = UTType(type as String)?.preferredFilenameExtension ?? "jpg"
  let copie = dossier.appendingPathComponent("photo.\(extensionFichier)")
  var refaite = false
  var fichier = copie
  if !recopier(lecture, type: type, sens: trouve.sens, vers: copie) || !estPropre(copie) {
    fichier = dossier.appendingPathComponent("photo.jpg")
    refaite = true
    guard refaire(lecture, vers: fichier), estPropre(fichier) else { return nil }
  }
  return PhotoPropre(
    fichier: fichier, lieu: trouve.lieu, appareil: trouve.appareil, prise: trouve.prise,
    refaite: refaite)
}

/// Ce que l'appareil a noté dans la photo.
private struct Notes {
  var lieu: (Double, Double)?
  var appareil: String?
  var prise: String?
  var sens = 1

  init(_ image: CGImageSource) {
    let tout = CGImageSourceCopyPropertiesAtIndex(image, 0, nil) as? [CFString: Any] ?? [:]
    sens = tout[kCGImagePropertyOrientation] as? Int ?? 1
    let boitier = tout[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
    appareil = boitier?[kCGImagePropertyTIFFModel] as? String
    let vue = tout[kCGImagePropertyExifDictionary] as? [CFString: Any]
    prise = vue?[kCGImagePropertyExifDateTimeOriginal] as? String
    if let gps = tout[kCGImagePropertyGPSDictionary] as? [CFString: Any],
      let latitude = gps[kCGImagePropertyGPSLatitude] as? Double,
      let longitude = gps[kCGImagePropertyGPSLongitude] as? Double
    {
      let sud = gps[kCGImagePropertyGPSLatitudeRef] as? String == "S"
      let ouest = gps[kCGImagePropertyGPSLongitudeRef] as? String == "W"
      lieu = (sud ? -latitude : latitude, ouest ? -longitude : longitude)
    }
  }
}

private func recopier(_ image: CGImageSource, type: CFString, sens: Int, vers fichier: URL) -> Bool {
  guard
    let sortie = CGImageDestinationCreateWithURL(
      fichier as CFURL, type, CGImageSourceGetCount(image), nil)
  else { return false }
  // Le sens de la photo est la seule note qui serve à l'afficher.
  let notes = CGImageMetadataCreateMutable()
  if sens > 1 {
    CGImageMetadataSetValueMatchingImageProperty(
      notes, kCGImagePropertyTIFFDictionary, kCGImagePropertyTIFFOrientation, sens as CFNumber)
  }
  let options =
    [kCGImageDestinationMetadata: notes, kCGImageDestinationMergeMetadata: false] as CFDictionary
  return CGImageDestinationCopyImageSource(sortie, image, options, nil)
}

/// Une image neuve, à la taille d'une photo de 12 millions de pixels : une
/// extension n'a droit qu'à un peu de mémoire.
private func refaire(_ image: CGImageSource, vers fichier: URL) -> Bool {
  let taille =
    [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: 4032,
    ] as CFDictionary
  guard let copie = CGImageSourceCreateThumbnailAtIndex(image, 0, taille),
    let sortie = CGImageDestinationCreateWithURL(
      fichier as CFURL, UTType.jpeg.identifier as CFString, 1, nil)
  else { return false }
  CGImageDestinationAddImage(
    sortie, copie, [kCGImageDestinationLossyCompressionQuality: 0.92] as CFDictionary)
  return CGImageDestinationFinalize(sortie)
}

/// Relit la copie : on ne promet que ce qu'on a vérifié.
private func estPropre(_ fichier: URL) -> Bool {
  guard let image = CGImageSourceCreateWithURL(fichier as CFURL, nil),
    CGImageSourceGetCount(image) > 0
  else { return false }
  let tout = CGImageSourceCopyPropertiesAtIndex(image, 0, nil) as? [CFString: Any] ?? [:]
  let notes = Notes(image)
  return tout[kCGImagePropertyGPSDictionary] == nil && notes.appareil == nil && notes.prise == nil
}
