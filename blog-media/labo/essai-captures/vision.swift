// Lit chaque image avec la reconnaissance de texte d'Apple (Vision, sur l'appareil) et compare aux adresses attendues.
import Foundation
import Vision
import ImageIO

struct Cas: Decodable { let f: String; let t: String; let d: [String] }
let dossier = URL(fileURLWithPath: CommandLine.arguments[1])
let cas = try JSONDecoder().decode([Cas].self, from: Data(contentsOf: dossier.appendingPathComponent("attendu.json")))
var juste: [String: Int] = [:], total: [String: Int] = [:], rates: [String: [String]] = [:]
var cyrillique = 0, duree = 0.0
let modele = VNRecognizeTextRequest()
print("macOS \(ProcessInfo.processInfo.operatingSystemVersionString), révision \(modele.revision)")
print("langues : \((try? modele.supportedRecognitionLanguages()) ?? [])")
for c in cas {
    guard let source = CGImageSourceCreateWithURL(dossier.appendingPathComponent("img/\(c.f)") as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { print("illisible : \(c.f)"); continue }
    let demande = VNRecognizeTextRequest()
    demande.recognitionLevel = .accurate
    demande.usesLanguageCorrection = false
    demande.recognitionLanguages = ["fr-FR", "en-US"]
    let debut = Date()
    try VNImageRequestHandler(cgImage: image).perform([demande])
    duree += Date().timeIntervalSince(debut)
    let brut = (demande.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined()
    if brut.unicodeScalars.contains(where: { (0x400...0x4FF).contains($0.value) }) && c.t != "imitation" { cyrillique += 1 }
    let lu = brut.lowercased().filter { !$0.isWhitespace }
    for adresse in c.d {
        total[c.t, default: 0] += 1
        if lu.contains(adresse.lowercased()) { juste[c.t, default: 0] += 1 } else { rates[c.t, default: []].append(adresse) }
    }
    if c.t == "imitation" { print("--- imitations lues : \(brut)") }
}
for t in ["message", "vraie", "imitation"] { print("\(t) : \(juste[t] ?? 0)/\(total[t] ?? 0) lues juste ; ratées : \((rates[t] ?? []).joined(separator: " "))") }
print("images avec des lettres cyrilliques par erreur : \(cyrillique) ; \(Int(duree * 1000) / max(cas.count, 1)) ms par image")
