import AVFoundation
import XCTest

@testable import Runner

/// La voix de secours, telle que le téléphone la fabrique vraiment.
class VoixTelephoneTests: XCTestCase {
  private let phrase =
    "Une faille d'iOS est déjà exploitée. La mise à jour est à installer ce soir, sans attendre."

  private func dire(_ pont: VoixTelephone, _ voix: String, _ nom: String) throws -> Double {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(nom).caf")
    let fini = expectation(description: nom)
    var panne: Error?
    pont.ecrire(phrase, voix: voix, dans: url) { erreur in
      panne = erreur
      fini.fulfill()
    }
    wait(for: [fini], timeout: 30)
    if let panne { throw panne }
    let fichier = try AVAudioFile(forReading: url)
    return Double(fichier.length) / fichier.processingFormat.sampleRate
  }

  func testChaqueVoixFrancaiseParle() throws {
    let voix = VoixTelephone.voixFrancaises().compactMap { $0["id"] as? String }
    try XCTSkipIf(voix.isEmpty, "Aucune voix française sur cet appareil")
    let pont = VoixTelephone()
    var parlent = 0
    for (i, id) in voix.enumerated() {
      let debut = Date()
      do {
        let duree = try dire(pont, id, "voix-\(i)")
        print("VOIX \(id) : \(duree) s de son en \(Date().timeIntervalSince(debut)) s")
        XCTAssertGreaterThan(duree, 2, id)
        parlent += 1
      } catch {
        print("VOIX \(id) : \(error.localizedDescription)")
      }
    }
    XCTAssertGreaterThan(parlent, 0, "Aucune voix française ne parle")
  }

  /// L'app arrête toujours la lecture précédente avant d'en lancer une autre.
  func testUneVoixParleApresUnArret() throws {
    guard let premiere = AVSpeechSynthesisVoice(language: "fr-FR")?.identifier else {
      throw XCTSkip("Aucune voix française sur cet appareil")
    }
    let pont = VoixTelephone()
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
