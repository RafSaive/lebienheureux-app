import AVFoundation
import Flutter

/// Pont vers la synthèse vocale d'iOS (`lib/ecoute/moteur_telephone.dart`) :
/// liste les voix françaises et écrit un texte dit à voix haute dans un
/// fichier audio, que le lecteur de l'app joue ensuite.
final class VoixTelephone: NSObject {
  enum Panne: LocalizedError {
    case arretee, muette

    var errorDescription: String? {
      switch self {
      case .arretee: return "La lecture a été arrêtée."
      case .muette: return "Cette voix ne répond pas."
      }
    }
  }

  /// Au-delà, une voix qui n'a rien dit ne dira plus rien.
  var patience: TimeInterval = 12

  private var synthese = AVSpeechSynthesizer()
  // Une seule écriture à la fois : les morceaux arrivent l'un après l'autre.
  private var enCours: Ecriture?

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
      ecrire(texte, voix: arguments["voix"] as? String, dans: URL(fileURLWithPath: chemin)) {
        erreur in
        resultat(
          erreur.map {
            FlutterError(code: "synthese", message: $0.localizedDescription, details: nil)
          })
      }
    case "arreter":
      arreter()
      resultat(nil)
    default:
      resultat(FlutterMethodNotImplemented)
    }
  }

  static func voixFrancaises() -> [[String: Any]] {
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

  /// Dit [texte] dans un fichier. [fini] est toujours appelé, une seule fois,
  /// sur le fil principal.
  func ecrire(
    _ texte: String, voix: String?, dans url: URL, fini: @escaping (Error?) -> Void
  ) {
    arreter()
    let phrase = AVSpeechUtterance(string: texte)
    phrase.voice =
      voix.flatMap(AVSpeechSynthesisVoice.init(identifier:))
      ?? AVSpeechSynthesisVoice(language: "fr-FR")
    try? FileManager.default.removeItem(at: url)

    let travail = Ecriture(url: url, patience: patience, fini: fini)
    enCours = travail
    // La fin s'annonce par le délégué, parfois seulement par un tampon vide.
    synthese.delegate = travail
    synthese.write(phrase) { travail.recevoir($0) }
  }

  func arreter() {
    guard let travail = enCours else { return }
    enCours = nil
    guard !travail.termine else { return }
    travail.finir(Panne.arretee)
    // Une synthèse interrompue peut rester muette ensuite : on en prend une
    // neuve. Et on n'arrête jamais une synthèse qui ne parle pas.
    synthese.delegate = nil
    synthese.stopSpeaking(at: .immediate)
    synthese = AVSpeechSynthesizer()
  }
}

/// Un morceau de texte en train de devenir un fichier. Les tampons arrivent
/// sur un fil d'iOS, l'arrêt et la surveillance sur le fil principal.
private final class Ecriture: NSObject, AVSpeechSynthesizerDelegate {
  private let url: URL
  private let patience: TimeInterval
  private let fini: (Error?) -> Void
  private let verrou = NSLock()
  private var fichier: AVAudioFile?
  private var clos = false
  private var dernierSigne = Date()
  // Le silence à constater avant de fermer, une fois la fin annoncée.
  private var calme: TimeInterval?
  private var garde: Timer?

  init(url: URL, patience: TimeInterval, fini: @escaping (Error?) -> Void) {
    self.url = url
    self.patience = patience
    self.fini = fini
    super.init()
    garde = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
      self?.surveiller()
    }
  }

  var termine: Bool { verrou.withLock { clos } }

  func recevoir(_ tampon: AVAudioBuffer) {
    guard let pcm = tampon as? AVAudioPCMBuffer else { return }
    // Un tampon vide annonce la fin, sauf avant le premier son. Il peut aussi
    // séparer deux phrases : la suite a trois secondes pour arriver.
    if pcm.frameLength == 0 {
      if verrou.withLock({ fichier != nil }) { annoncerFin(calme: 3) }
      return
    }
    do {
      try verrou.withLock {
        guard !clos else { return }
        dernierSigne = Date()
        if fichier == nil {
          fichier = try AVAudioFile(
            forWriting: url, settings: pcm.format.settings,
            commonFormat: pcm.format.commonFormat, interleaved: pcm.format.isInterleaved)
        }
        try fichier?.write(from: pcm)
      }
    } catch {
      finir(error)
    }
  }

  /// La fin est annoncée, mais des sons peuvent encore être en route : on ne
  /// ferme qu'après [calme] secondes sans rien recevoir.
  private func annoncerFin(calme duree: TimeInterval) {
    verrou.withLock {
      calme = min(calme ?? duree, duree)
      dernierSigne = Date()
    }
    fermerAuCalme(dans: duree)
  }

  private func fermerAuCalme(dans delai: TimeInterval) {
    DispatchQueue.main.asyncAfter(deadline: .now() + delai) { [self] in
      guard !termine else { return }
      let (reste, muette) = verrou.withLock {
        ((calme ?? 0) - Date().timeIntervalSince(dernierSigne), fichier == nil)
      }
      if reste > 0.01 {
        fermerAuCalme(dans: reste)
      } else {
        finir(muette ? VoixTelephone.Panne.muette : nil)
      }
    }
  }

  func finir(_ erreur: Error? = nil) {
    let premier: Bool = verrou.withLock {
      guard !clos else { return false }
      clos = true
      if erreur == nil { respirer() }
      fichier = nil  // Ferme le fichier avant de rendre la main.
      return true
    }
    guard premier else { return }
    DispatchQueue.main.async { [self] in
      garde?.invalidate()
      fini(erreur)
    }
  }

  /// Une respiration entre deux paragraphes.
  private func respirer() {
    guard let fichier,
      let silence = AVAudioPCMBuffer(
        pcmFormat: fichier.processingFormat,
        frameCapacity: AVAudioFrameCount(fichier.processingFormat.sampleRate * 0.35))
    else { return }
    silence.frameLength = silence.frameCapacity
    for tampon in UnsafeMutableAudioBufferListPointer(silence.mutableAudioBufferList) {
      if let donnees = tampon.mData { memset(donnees, 0, Int(tampon.mDataByteSize)) }
    }
    try? fichier.write(from: silence)
  }

  /// Jamais d'attente sans fin : si iOS oublie d'annoncer la fin, on garde ce
  /// qui a été dit ; s'il n'a rien dit, l'app essaie une autre voix.
  private func surveiller() {
    let (attente, muette) = verrou.withLock {
      (Date().timeIntervalSince(dernierSigne), fichier == nil)
    }
    guard attente > patience else { return }
    finir(muette ? VoixTelephone.Panne.muette : nil)
  }

  func speechSynthesizer(_: AVSpeechSynthesizer, didFinish _: AVSpeechUtterance) {
    annoncerFin(calme: 0.5)
  }

  func speechSynthesizer(_: AVSpeechSynthesizer, didCancel _: AVSpeechUtterance) {
    finir(VoixTelephone.Panne.arretee)
  }
}
