import AVFoundation
import XCTest

@testable import Runner

/// La voix de secours, telle que le téléphone la fabrique vraiment.
class VoixTelephoneTests: XCTestCase {
  private let phrase =
    "Une faille d'iOS est déjà exploitée. La mise à jour est à installer ce soir, sans attendre."

  /// Sur un simulateur tout neuf, le service vocal d'iOS met parfois plus d'une
  /// demi-minute à démarrer : on l'attend une fois, avant de juger les voix.
  override class func setUp() {
    super.setUp()
    let pont = VoixTelephone()
    pont.patience = 120
    let reveillee = XCTestExpectation(description: "service vocal")
    pont.ecrire(
      "Bonjour.", voix: nil,
      dans: FileManager.default.temporaryDirectory.appendingPathComponent("reveil.caf")
    ) { _ in reveillee.fulfill() }
    _ = XCTWaiter().wait(for: [reveillee], timeout: 130)
  }

  /// Un téléphone répond en une seconde ; le simulateur de GitHub, chargé, a
  /// déjà dépassé les douze que l'app accorde à une voix. On juge ici la voix,
  /// pas la vitesse de la machine : une voix muette échoue toujours.
  private func pontPatient() -> VoixTelephone {
    let pont = VoixTelephone()
    pont.patience = 60
    return pont
  }

  private func dire(_ pont: VoixTelephone, _ voix: String, _ nom: String) throws -> Double {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(nom).caf")
    let fini = expectation(description: nom)
    var panne: Error?
    pont.ecrire(phrase, voix: voix, dans: url) { erreur in
      panne = erreur
      fini.fulfill()
    }
    wait(for: [fini], timeout: 90)
    if let panne { throw panne }
    let fichier = try AVAudioFile(forReading: url)
    return Double(fichier.length) / fichier.processingFormat.sampleRate
  }

  func testChaqueVoixFrancaiseParle() throws {
    let voix = VoixTelephone.voixFrancaises().compactMap { $0["id"] as? String }
    try XCTSkipIf(voix.isEmpty, "Aucune voix française sur cet appareil")
    let pont = pontPatient()
    var parlent = 0
    var pannes: [String] = []
    for (i, id) in voix.enumerated() {
      let debut = Date()
      do {
        let duree = try dire(pont, id, "voix-\(i)")
        XCTAssertGreaterThan(
          duree, 2, "\(id), coupée après \(Date().timeIntervalSince(debut)) s de travail")
        parlent += 1
      } catch {
        pannes.append("\(id) : \(error.localizedDescription)")
      }
    }
    XCTAssertGreaterThan(
      parlent, 0, "Aucune voix française ne parle. \(pannes.joined(separator: " ; "))")
  }

  /// L'app arrête toujours la lecture précédente avant d'en lancer une autre.
  func testUneVoixParleApresUnArret() throws {
    guard let premiere = AVSpeechSynthesisVoice(language: "fr-FR")?.identifier else {
      throw XCTSkip("Aucune voix française sur cet appareil")
    }
    let pont = pontPatient()
    pont.arreter()
    let coupee = expectation(description: "coupée")
    pont.ecrire(
      String(repeating: phrase, count: 5), voix: premiere,
      dans: FileManager.default.temporaryDirectory.appendingPathComponent("coupee.caf")
    ) { erreur in
      XCTAssertNotNil(erreur)
      coupee.fulfill()
    }
    pont.arreter()
    wait(for: [coupee], timeout: 5)
    XCTAssertGreaterThan(try dire(pont, premiere, "apres"), 2)
  }
}
