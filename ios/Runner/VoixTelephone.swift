import AVFoundation
import Flutter

/// Pont vers la synthèse vocale d'iOS (`lib/ecoute/moteur_telephone.dart`) :
/// liste les voix françaises et écrit un texte dit à voix haute dans un
/// fichier audio, que le lecteur de l'app joue ensuite.
final class VoixTelephone: NSObject {
  private let synthese = AVSpeechSynthesizer()
  // Une seule écriture à la fois : les morceaux arrivent l'un après l'autre.
  private var enCours: UUID?

  static func enregistrer(_ messager: FlutterBinaryMessenger) {
    let pont = VoixTelephone()
    let canal = FlutterMethodChannel(name: "be.lebienheureux/voix", binaryMessenger: messager)
    canal.setMethodCallHandler { appel, resultat in pont.repondre(appel, resultat) }
  }

  private func repondre(_ appel: FlutterMethodCall, _ resultat: @escaping FlutterResult) {
    switch appel.method {
    case "voix":
      resultat(Self.voixFrancaises())
    case "dire":
      guard let arguments = appel.arguments as? [String: Any],
        let texte = arguments["texte"] as? String,
        let chemin = arguments["chemin"] as? String
      else {
        resultat(FlutterError(code: "arguments", message: nil, details: nil))
        return
      }
      ecrire(texte, voix: arguments["voix"] as? String, chemin: chemin, resultat)
    case "arreter":
      enCours = nil
      synthese.stopSpeaking(at: .immediate)
      resultat(nil)
    default:
      resultat(FlutterMethodNotImplemented)
    }
  }

  private static func voixFrancaises() -> [[String: Any]] {
    AVSpeechSynthesisVoice.speechVoices()
      .filter { voix in
        voix.language.hasPrefix("fr")
          // Les voix « Eloquence » datent des lecteurs d'écran des années 90.
          && !voix.identifier.lowercased().contains("eloquence")
      }
      .map { voix in
        let qualite: Int
        switch voix.quality {
        case .premium: qualite = 2
        case .enhanced: qualite = 1
        default: qualite = 0
        }
        return [
          "id": voix.identifier, "nom": voix.name, "langue": voix.language, "qualite": qualite,
        ]
      }
  }

  private func ecrire(
    _ texte: String, voix: String?, chemin: String, _ resultat: @escaping FlutterResult
  ) {
    let phrase = AVSpeechUtterance(string: texte)
    phrase.voice =
      voix.flatMap(AVSpeechSynthesisVoice.init(identifier:))
      ?? AVSpeechSynthesisVoice(language: "fr-FR")
    // Une respiration entre deux paragraphes.
    phrase.postUtteranceDelay = 0.35

    let url = URL(fileURLWithPath: chemin)
    try? FileManager.default.removeItem(at: url)
    let travail = UUID()
    enCours = travail
    var fichier: AVAudioFile?
    var fini = false

    func terminer(_ erreur: Error? = nil) {
      guard !fini else { return }
      fini = true
      fichier = nil  // Ferme le fichier avant de rendre la main.
      DispatchQueue.main.async {
        if let erreur {
          resultat(
            FlutterError(code: "synthese", message: erreur.localizedDescription, details: nil))
        } else {
          resultat(nil)
        }
      }
    }

    synthese.write(phrase) { [weak self] tampon in
      guard let self, self.enCours == travail else { return terminer(CancellationError()) }
      guard let pcm = tampon as? AVAudioPCMBuffer else { return }
      // Un tampon vide annonce la fin de la phrase.
      guard pcm.frameLength > 0 else { return terminer() }
      do {
        if fichier == nil {
          fichier = try AVAudioFile(
            forWriting: url, settings: pcm.format.settings,
            commonFormat: pcm.format.commonFormat, interleaved: pcm.format.isInterleaved)
        }
        try fichier?.write(from: pcm)
      } catch {
        terminer(error)
      }
    }
  }
}
