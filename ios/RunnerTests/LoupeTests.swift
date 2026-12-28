import CoreImage.CIFilterBuiltins
import SwiftUI
import WebKit
import XCTest

@testable import Runner

/// La loupe sur l'iPhone : ce qu'Apple lit d'une capture, les liens cachés
/// d'un message copié, et la page du menu Partager.
@MainActor
class LoupeTests: XCTestCase {
  private let arnaque = [
    "bpost : votre colis est retenu.", "Payez 1,99 € de frais de douane :",
    "https://bpost-colis.example/payer",
  ]

  /// Une fausse capture d'écran, d'un iPhone de 390 points de large.
  private func capture(_ lignes: [String], code: String? = nil) -> UIImage {
    let taille = CGSize(width: 390, height: 844)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 3
    return UIGraphicsImageRenderer(size: taille, format: format).image { dessin in
      UIColor.white.setFill()
      dessin.fill(CGRect(origin: .zero, size: taille))
      for (i, ligne) in lignes.enumerated() {
        (ligne as NSString).draw(
          at: CGPoint(x: 24, y: 120 + 30 * CGFloat(i)),
          withAttributes: [.font: UIFont.systemFont(ofSize: 17)])
      }
      guard let code else { return }
      let filtre = CIFilter.qrCodeGenerator()
      filtre.message = Data(code.utf8)
      guard let points = filtre.outputImage,
        let carre = CIContext().createCGImage(points, from: points.extent)
      else { return }
      dessin.cgContext.interpolationQuality = .none
      UIImage(cgImage: carre).draw(in: CGRect(x: 95, y: 400, width: 200, height: 200))
    }
  }

  private func fichier(_ image: UIImage) throws -> URL {
    let ou = FileManager.default.temporaryDirectory
      .appendingPathComponent("\(UUID().uuidString).png")
    try XCTUnwrap(image.pngData()).write(to: ou)
    return ou
  }

  func testLitUneCaptureEtSonQRCode() throws {
    let code = "https://parking-amende.example/p"
    let image = try XCTUnwrap(
      LectureImage.ouvrir(try fichier(capture(arnaque, code: code))))
    let lu = LectureImage.lire(image)
    XCTAssertEqual(lu["codes"] as? [String], [code])

    let lignes = try XCTUnwrap(lu["lignes"] as? [[String: Any]])
    let adresse = try XCTUnwrap(
      lignes.first { ($0["t"] as? String)?.contains("bpost-colis.example") == true },
      "lu : \(lignes.map { $0["t"] ?? "" })")
    // La troisième ligne est à 180 points du haut, sur 844.
    XCTAssertEqual(try XCTUnwrap(adresse["y0"] as? Double), 180.0 / 844, accuracy: 0.02)
    XCTAssertEqual(try XCTUnwrap(adresse["x0"] as? Double), 24.0 / 390, accuracy: 0.02)
  }

  func testUneGrandeImageSeReduit() throws {
    let image = try XCTUnwrap(LectureImage.ouvrir(try fichier(capture(arnaque)), cote: 600))
    XCTAssertEqual(max(image.width, image.height), 600)
    XCTAssertEqual(
      LectureImage.adresse(image)?.hasPrefix("data:image/jpeg;base64,"), true)
  }

  func testUnMessageColleGardeSesLiensCaches() throws {
    let html = "<p>Suivre mon colis : <a href=\"https://bpost-colis.example\">bpost.be</a></p>"
    let presse = UIPasteboard.withUniqueName()
    defer { UIPasteboard.remove(withName: presse.name) }
    presse.items = [[
      "public.utf8-plain-text": "Suivre mon colis : bpost.be", "public.html": Data(html.utf8),
    ]]
    let contenu = Loupe.contenu(presse)
    XCTAssertEqual(contenu["texte"], "Suivre mon colis : bpost.be")
    XCTAssertEqual(contenu["html"], html)

    let archive = try PropertyListSerialization.data(
      fromPropertyList: ["WebMainResource": ["WebResourceData": Data(html.utf8)]],
      format: .binary, options: 0)
    XCTAssertEqual(Loupe.html(archive: archive), html)
  }

  /// La feuille du menu Partager, d'un bout à l'autre : la capture est lue, la
  /// page la juge et montre l'adresse.
  func testLaFeuilleDuMenuPartagerJugeUneCapture() async throws {
    let image = try XCTUnwrap(LectureImage.ouvrir(try fichier(capture(arnaque))))
    let avis = try await juger("arnaque") {
      LectureImage.lire(image).merging(["image": LectureImage.adresse(image) ?? ""]) { $1 }
    }
    XCTAssertTrue(avis.contains("arnaque"), avis)
  }

  func testLaFeuilleDuMenuPartagerJugeUnMessage() async throws {
    let avis = try await juger("texte") { [arnaque] in
      ["texte": arnaque.joined(separator: "\n")]
    }
    XCTAssertTrue(avis.contains("arnaque"), avis)
  }

  private func juger(_ nom: String, _ lire: @escaping () async -> [String: Any]) async throws
    -> String
  {
    let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
    let fenetre = UIWindow(windowScene: scene)
    fenetre.rootViewController = UIHostingController(rootView: LoupeView(lire: lire) {})
    fenetre.makeKeyAndVisible()
    defer { fenetre.isHidden = true }

    var avis = ""
    for _ in 0..<120 where avis.isEmpty {
      try await Task.sleep(nanoseconds: 500_000_000)
      guard let page = Self.page(fenetre) else { continue }
      let vu = try? await page.evaluateJavaScript(
        "(document.querySelector('.lp-avis strong') || {}).textContent || ''")
      avis = (vu as? String).flatMap { $0.hasPrefix("Je lis") ? nil : $0 } ?? ""
    }
    try await Task.sleep(nanoseconds: 800_000_000)

    // À regarder dans les fichiers de la vérification (GitHub Actions).
    let photo = UIGraphicsImageRenderer(bounds: fenetre.bounds).image { _ in
      fenetre.drawHierarchy(in: fenetre.bounds, afterScreenUpdates: true)
    }
    let joint = XCTAttachment(image: photo)
    joint.name = "loupe-\(nom)"
    joint.lifetime = .keepAlways
    add(joint)
    return avis.lowercased()
  }

  private static func page(_ vue: UIView) -> WKWebView? {
    if let page = vue as? WKWebView { return page }
    for sous in vue.subviews {
      if let trouvee = Self.page(sous) { return trouvee }
    }
    return nil
  }
}
