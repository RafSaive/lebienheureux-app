import ImageIO
import UniformTypeIdentifiers
import XCTest

/// Le Labo du menu Partager doit nettoyer comme celui de l'app : les cas sont
/// ceux de `test/labo_test.dart`.
class NettoyeurTests: XCTestCase {
  private struct Cas: Decodable {
    let texte: String
    let propre: String?
    let site: String?
    let retires: [String]?
    let gardes: [String]?
    let inconnus: [String]?
    let notes: Int?
    let raccourci: Bool?
  }

  func testLesMemesCasQueDansLApp() throws {
    let fichier = try XCTUnwrap(
      Bundle(for: Self.self).url(forResource: "nettoyeur_cas", withExtension: "json"))
    let tous = try JSONDecoder().decode([Cas].self, from: Data(contentsOf: fichier))
    XCTAssertFalse(tous.isEmpty)
    for cas in tous {
      let lien = nettoyerLien(cas.texte)
      XCTAssertEqual(lien?.propre.absoluteString, cas.propre, cas.texte)
      guard let lien else { continue }
      XCTAssertEqual(lien.site, cas.site, cas.texte)
      XCTAssertEqual(lien.retires.map(\.nom), cas.retires ?? [], cas.texte)
      XCTAssertEqual(lien.gardes.map(\.nom), cas.gardes ?? [], cas.texte)
      XCTAssertEqual(lien.inconnus, cas.inconnus ?? [], cas.texte)
      XCTAssertEqual(lien.notes.count, cas.notes ?? 0, cas.texte)
      XCTAssertEqual(lien.raccourci, cas.raccourci ?? false, cas.texte)
    }
  }
}

class PhotoSansLieuTests: XCTestCase {
  func testRetireLeLieuDUnJPEG() throws { try essayer(.jpeg, sens: 6) }
  func testRetireLeLieuDUnePhotoHEIC() throws { try essayer(.heic, sens: 6) }
  func testRetireLeLieuDUnPNG() throws { try essayer(.png, sens: 1) }

  /// Une petite photo prise à la gare des Guillemins, tenue de côté.
  private func essayer(_ type: UTType, sens: Int) throws {
    let original = FileManager.default.temporaryDirectory
      .appendingPathComponent("\(UUID().uuidString).photo")
    let dessin = try XCTUnwrap(
      CGContext(
        data: nil, width: 40, height: 30, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
    dessin.setFillColor(CGColor(red: 0.6, green: 0, blue: 0, alpha: 1))
    dessin.fill(CGRect(x: 0, y: 0, width: 20, height: 30))
    let sortie = try XCTUnwrap(
      CGImageDestinationCreateWithURL(
        original as CFURL, type.identifier as CFString, 1, nil))
    let notes: [CFString: Any] = [
      kCGImagePropertyOrientation: sens,
      kCGImagePropertyGPSDictionary: [
        kCGImagePropertyGPSLatitude: 50.6245, kCGImagePropertyGPSLatitudeRef: "N",
        kCGImagePropertyGPSLongitude: 5.5667, kCGImagePropertyGPSLongitudeRef: "E",
      ],
      kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFModel: "iPhone 18 Pro"],
      kCGImagePropertyExifDictionary: [
        kCGImagePropertyExifDateTimeOriginal: "2026:12:24 19:44:00"
      ],
    ]
    CGImageDestinationAddImage(
      sortie, try XCTUnwrap(dessin.makeImage()), notes as CFDictionary)
    XCTAssertTrue(CGImageDestinationFinalize(sortie))

    let propre = try XCTUnwrap(retirerLieu(original))
    XCTAssertEqual(try XCTUnwrap(propre.lieu).0, 50.6245, accuracy: 0.001)
    XCTAssertEqual(try XCTUnwrap(propre.lieu).1, 5.5667, accuracy: 0.001)
    XCTAssertEqual(propre.appareil, "iPhone 18 Pro")

    let relu = try XCTUnwrap(CGImageSourceCreateWithURL(propre.fichier as CFURL, nil))
    let reste =
      CGImageSourceCopyPropertiesAtIndex(relu, 0, nil) as? [CFString: Any] ?? [:]
    XCTAssertNil(reste[kCGImagePropertyGPSDictionary])
    XCTAssertNil(
      (reste[kCGImagePropertyTIFFDictionary] as? [CFString: Any])?[kCGImagePropertyTIFFModel])
    XCTAssertNil(
      (reste[kCGImagePropertyExifDictionary] as? [CFString: Any])?[
        kCGImagePropertyExifDateTimeOriginal])
    // La photo reste droite : soit le sens est gardé, soit l'image est tournée.
    if !propre.refaite {
      XCTAssertEqual(reste[kCGImagePropertyOrientation] as? Int ?? 1, sens)
    } else if sens == 6 {
      XCTAssertGreaterThan(
        try XCTUnwrap(reste[kCGImagePropertyPixelHeight] as? Int),
        try XCTUnwrap(reste[kCGImagePropertyPixelWidth] as? Int))
    }
  }
}
