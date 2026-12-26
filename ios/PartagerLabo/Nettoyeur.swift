import Foundation

// Le nettoyeur de liens du Labo, pour le menu Partager de l'iPhone. Mêmes
// règles et mêmes phrases que `lib/util/nettoyeur.dart` : à corriger aux deux
// endroits. Les deux passent les mêmes essais (`test/nettoyeur_cas.json`).

struct Traceur: Equatable {
  let nom: String
  let qui: String
  let explication: String
}

struct LienNettoye {
  let original: String
  let propre: URL
  var retires: [Traceur] = []
  /// Paramètres utiles, laissés en place (nom, rôle).
  var gardes: [(nom: String, role: String)] = []
  var notes: [String] = []
  var inconnus: [String] = []
  /// La destination est cachée derrière un service comme bit.ly.
  var raccourci = false

  var change: Bool { original != propre.absoluteString }

  /// Le nom du site où mène le lien, sans « www. ».
  var site: String { sansPrefixe(propre.host ?? "", ["www."]) }
}

/// Nettoie le premier lien trouvé dans `texte`, ou nil s'il n'y en a pas.
func nettoyerLien(_ texte: String) -> LienNettoye? {
  guard
    let trouve = texte.range(
      of: "https?://[^\\s<>\"']+", options: [.regularExpression, .caseInsensitive]),
    var adresse = URLComponents(string: String(texte[trouve])),
    adresse.host?.isEmpty == false
  else { return nil }
  let original = String(texte[trouve])

  var notes: [String] = []
  for _ in 0..<3 {
    guard let (cible, qui) = detour(adresse) else { break }
    notes.append(
      "Ce lien faisait un détour par \(qui), qui enregistre votre clic avant de vous renvoyer. "
        + "Voici la vraie destination.")
    adresse = cible
  }

  let hote = sansPrefixe((adresse.host ?? "").lowercased(), ["www.", "m.", "mobile."])
  let surX = ["x.com", "twitter.com"].contains(hote) && adresse.path.contains("/status/")

  var lien = LienNettoye(original: original, propre: adresse.url ?? URL(string: original)!)
  lien.notes = notes
  lien.raccourci = raccourcisseurs.contains(hote)

  var reste: [URLQueryItem] = []
  var vus: Set<String> = []
  for morceau in adresse.percentEncodedQueryItems ?? [] {
    let nom = morceau.name.removingPercentEncoding ?? morceau.name
    let premier = vus.insert(nom).inserted
    if let role = utiles[hote]?[nom] {
      if premier { lien.gardes.append((nom, role)) }
      reste.append(morceau)
    } else if surX {
      let explication =
        surXConnus[nom]
        ?? "Code ajouté au partage d’une publication X ; la publication s’ouvre sans lui."
      if premier { lien.retires.append(Traceur(nom: nom, qui: "X", explication: explication)) }
    } else if let connu = traceur(nom.lowercased()) {
      if premier {
        lien.retires.append(Traceur(nom: nom, qui: connu.qui, explication: connu.explication))
      }
    } else {
      if premier { lien.inconnus.append(nom) }
      reste.append(morceau)
    }
  }
  // L'adresse n'est réécrite que si un morceau part.
  guard !lien.retires.isEmpty else { return lien }
  adresse.percentEncodedQueryItems = reste.isEmpty ? nil : reste
  var propre = LienNettoye(original: original, propre: adresse.url ?? lien.propre)
  propre.retires = lien.retires
  propre.gardes = lien.gardes
  propre.notes = lien.notes
  propre.inconnus = lien.inconnus
  propre.raccourci = lien.raccourci
  return propre
}

// MARK: - Règles

private typealias Regle = (qui: String, explication: String)

private let campagne: Regle = (
  "Étiquette de campagne (Google Analytics et autres outils de statistiques)",
  "Dit au site d’où vous venez : quel réseau, quelle lettre d’information, quelle publicité."
)
private let googleAds: Regle = (
  "Google Ads", "Identifiant de clic : relie votre visite à une publicité Google."
)
private let instagram: Regle = (
  "Instagram",
  "Code ajouté quand on partage un lien depuis Instagram ; la page s’ouvre sans lui."
)
private let mailchimp: Regle = (
  "Mailchimp", "Identifiants de la lettre d’information et de son destinataire."
)

private let traceurs: [String: Regle] = [
  "fbclid": (
    "Facebook (Meta)",
    "Identifiant de clic : permet de relier votre visite à un clic fait sur Facebook."
  ),
  "gclid": googleAds, "gclsrc": googleAds, "gbraid": googleAds, "wbraid": googleAds,
  "dclid": (
    "Google (publicités display)", "Identifiant de clic sur une bannière publicitaire."
  ),
  "msclkid": (
    "Microsoft Advertising (Bing)",
    "Identifiant de clic : relie votre visite à une publicité Bing."
  ),
  "twclid": ("X (publicités)", "Identifiant de clic : relie votre visite à une publicité X."),
  "ttclid": (
    "TikTok (publicités)", "Identifiant de clic : relie votre visite à une publicité TikTok."
  ),
  "li_fat_id": ("LinkedIn", "Identifiant de clic LinkedIn."),
  "igsh": instagram, "igshid": instagram,
  "si": (
    "YouTube, Spotify",
    "Code de partage ajouté à chaque lien copié ; selon plusieurs analyses, il peut relier le "
      + "lien à la personne qui l’a partagé."
  ),
  "mc_cid": mailchimp, "mc_eid": mailchimp,
  "yclid": ("Yandex, Yahoo! Japan", "Identifiant de clic publicitaire."),
]

private func traceur(_ nom: String) -> Regle? {
  nom.hasPrefix("utm_") ? campagne : traceurs[nom]
}

private let surXConnus = [
  "s": "Comment le lien a été copié : 20 depuis la version web, 21 depuis iOS, etc.",
  "t": "Code qui change à chaque copie du même lien ; son rôle exact reste inconnu.",
]

private let utiles = [
  "youtube.com": [
    "v": "l’identifiant de la vidéo",
    "t": "le moment où démarre la vidéo",
    "list": "la playlist",
  ],
  "youtu.be": ["t": "le moment où démarre la vidéo"],
]

private let raccourcisseurs: Set<String> = [
  "t.co", "bit.ly", "tinyurl.com", "goo.gl", "ow.ly", "buff.ly", "lnkd.in", "amzn.to",
  "vm.tiktok.com", "is.gd", "rebrand.ly", "shorturl.at",
]

/// Google, Facebook, Instagram et YouTube font passer les liens par chez eux.
private func detour(_ adresse: URLComponents) -> (URLComponents, String)? {
  let regles: [(hote: String, chemin: String, cles: [String], qui: String)] = [
    ("(^|\\.)google\\.[a-z.]+$", "^/url$", ["q", "url"], "Google"),
    ("^lm?\\.facebook\\.com$", "^/l\\.php$", ["u"], "Facebook"),
    ("^l\\.instagram\\.com$", "^/?$", ["u"], "Instagram"),
    ("(^|\\.)youtube\\.com$", "^/redirect$", ["q"], "YouTube"),
  ]
  let hote = (adresse.host ?? "").lowercased()
  for regle in regles where correspond(hote, regle.hote) && correspond(adresse.path, regle.chemin) {
    for cle in regle.cles {
      let valeur = adresse.queryItems?.first { $0.name == cle }?.value ?? ""
      if valeur.isEmpty { continue }
      guard correspond(valeur.lowercased(), "^https?://"),
        let cible = URLComponents(string: valeur), cible.host?.isEmpty == false
      else { return nil }
      return (cible, regle.qui)
    }
  }
  return nil
}

private func correspond(_ texte: String, _ motif: String) -> Bool {
  texte.range(of: motif, options: .regularExpression) != nil
}

private func sansPrefixe(_ hote: String, _ prefixes: [String]) -> String {
  prefixes.first { hote.hasPrefix($0) }.map { String(hote.dropFirst($0.count)) } ?? hote
}
