import SwiftUI
import WidgetKit

// Les trois widgets qui lisent ce que l'app a déposé sur le téléphone
// (`lib/services/petits_widgets.dart`). Ils ne vont jamais sur le réseau.

// MARK: - Contenus

/// Un petit texte JSON, rangé par l'app dans l'espace partagé.
protocol Contenu: Decodable {
    static var cle: String { get }
    static var vide: Self { get }
    /// Montré dans la galerie des widgets.
    static var exemple: Self { get }
    /// Le moment où ce contenu n'a plus de sens.
    var fin: Date? { get }
}

extension Contenu {
    var fin: Date? { nil }

    static func lire(_ maintenant: Date = Date()) -> Self {
        let depot = UserDefaults(suiteName: "group.be.lebienheureux.lebienheureux")
        guard let texte = depot?.string(forKey: cle),
            let contenu = try? JSONDecoder().decode(Self.self, from: Data(texte.utf8)),
            contenu.fin.map({ $0 > maintenant }) ?? true
        else { return vide }
        return contenu
    }
}

struct ContenuPause: Contenu {
    static let cle = "pause"
    static let vide = ContenuPause(annonce: nil, titres: nil)
    static let exemple = ContenuPause(
        annonce: "Trois articles, cinq minutes",
        titres: [
            "Les réglages à faire avant d’offrir un appareil connecté",
            "Pourquoi votre box chauffe derrière la télé",
            "Le capybara a testé pour vous : une journée sans notification",
        ])

    let annonce: String?
    let titres: [String]?

    var phrase: String {
        annonce.flatMap { $0.isEmpty ? nil : $0 } ?? "Le journal attend, sans faire de bruit."
    }
}

struct ContenuEcheance: Contenu {
    static let cle = "echeance"
    static let vide = ContenuEcheance(titre: nil, mois: nil, jour: nil, enClair: nil, limite: nil)
    static let exemple = ContenuEcheance(
        titre: "Faire une copie de ses photos", mois: "DÉC.", jour: "31",
        enClair: "avant le 31 décembre", limite: nil)

    let titre: String?
    let mois: String?
    let jour: String?
    let enClair: String?
    /// Dernier jour valable, `2026-12-31`.
    let limite: String?

    /// À minuit, au bout du dernier jour : le widget se vide sans l'app.
    var fin: Date? {
        guard let limite else { return nil }
        let lecteur = DateFormatter()
        lecteur.locale = Locale(identifier: "en_US_POSIX")
        lecteur.dateFormat = "yyyy-MM-dd"
        return lecteur.date(from: limite)
            .flatMap { Calendar.current.date(byAdding: .day, value: 1, to: $0) }
    }
}

struct ContenuDossier: Contenu {
    static let cle = "dossier"
    static let vide = ContenuDossier(
        id: nil, nom: nil, compteur: nil, legende: nil, fait: nil, nouveautes: nil)
    static let exemple = ContenuDossier(
        id: nil, nom: "GTA VI", compteur: "35", legende: "jours depuis la sortie",
        fait: "La version PC n’a toujours pas de date.", nouveautes: 1)

    let id: Int?
    let nom: String?
    let compteur: String?
    let legende: String?
    let fait: String?
    let nouveautes: Int?

    var signe: String {
        switch nouveautes ?? 0 {
        case 0: return "DOSSIER SUIVI"
        case 1: return "DOSSIER SUIVI • 1 NOUVEAUTÉ"
        case let n: return "DOSSIER SUIVI • \(n) NOUVEAUTÉS"
        }
    }
}

// MARK: - Chronologie

struct Depot<C: Contenu>: TimelineEntry {
    let date: Date
    let contenu: C
}

struct DepotProvider<C: Contenu>: TimelineProvider {
    func placeholder(in context: Context) -> Depot<C> {
        Depot(date: Date(), contenu: .exemple)
    }

    func getSnapshot(in context: Context, completion: @escaping (Depot<C>) -> Void) {
        completion(Depot(date: Date(), contenu: context.isPreview ? .exemple : .lire()))
    }

    /// L'app réveille le widget quand elle a du neuf ; seule la fin d'une
    /// échéance se prévoit d'avance.
    func getTimeline(in context: Context, completion: @escaping (Timeline<Depot<C>>) -> Void) {
        let contenu = C.lire()
        var entrees = [Depot(date: Date(), contenu: contenu)]
        if let fin = contenu.fin { entrees.append(Depot(date: fin, contenu: .vide)) }
        completion(Timeline(entries: entrees, policy: .never))
    }
}

/// L'adresse d'une page de l'app, reconnue par home_widget.
private func lien(_ chemin: String) -> URL { URL(string: "lebienheureux://\(chemin)?homeWidget")! }

private struct Signe: View {
    let texte: String

    init(_ texte: String) { self.texte = texte }

    var body: some View {
        Text(texte)
            .font(.system(size: 9.5, weight: .semibold))
            .foregroundStyle(Journal.rouge)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .widgetAccentable()
    }
}

/// Sur l'écran verrouillé : trois lignes, sans couleur.
private struct Verrouille: View {
    let signe: String
    let titre: String
    var suite = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(signe).font(.system(size: 10, weight: .semibold)).lineLimit(1).widgetAccentable()
            Text(titre).font(.headline).lineLimit(suite.isEmpty ? 2 : 1).minimumScaleFactor(0.85)
            if !suite.isEmpty { Text(suite).font(.caption).lineLimit(1) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetBackground(.clear, padded: false)
    }
}

// MARK: - « Votre pause est prête »

struct PauseWidgetView: View {
    @Environment(\.widgetFamily) private var famille
    let contenu: ContenuPause

    private var titres: [String] { contenu.titres ?? [] }

    var body: some View {
        dessin.widgetURL(lien("pause"))
    }

    @ViewBuilder
    private var dessin: some View {
        switch famille {
        case .accessoryInline:
            Text(contenu.phrase)
        case .accessoryRectangular:
            Verrouille(
                signe: "VOTRE PAUSE EST PRÊTE", titre: contenu.phrase, suite: titres.first ?? "")
        case .systemSmall:
            VStack(alignment: .leading, spacing: 5) {
                capybara(44)
                Spacer(minLength: 0)
                Signe("VOTRE PAUSE EST PRÊTE")
                Text(contenu.phrase)
                    .font(Journal.titre(17))
                    .foregroundStyle(Journal.encre)
                    .lineLimit(3)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .widgetBackground(Journal.papier)
        default:
            // Trois titres, ou moins sur un petit téléphone.
            ViewThatFits(in: .vertical) {
                avecTitres(3)
                avecTitres(2)
                avecTitres(1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .widgetBackground(Journal.papier)
        }
    }

    private func avecTitres(_ nombre: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 11) {
                capybara(46)
                VStack(alignment: .leading, spacing: 1) {
                    Signe("VOTRE PAUSE EST PRÊTE")
                    Text(contenu.phrase)
                        .font(Journal.titre(18))
                        .foregroundStyle(Journal.encre)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                }
            }
            if !titres.isEmpty {
                Rectangle().fill(Journal.filet).frame(height: 1)
                ForEach(titres.prefix(nombre), id: \.self) { titre in
                    Text(titre)
                        .font(Journal.titre(13))
                        .foregroundStyle(Journal.encre)
                        .lineLimit(1)
                }
            }
        }
    }

    private func capybara(_ taille: CGFloat) -> some View {
        Image("Capybara")
            .resizable()
            .enCouleurs()
            .scaledToFit()
            .frame(width: taille, height: taille)
            .accessibilityHidden(true)
    }
}

struct PauseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PauseWidget", provider: DepotProvider<ContenuPause>()) {
            PauseWidgetView(contenu: $0.contenu)
        }
        .configurationDisplayName("Votre pause est prête")
        .description("Les titres du moment, et combien de temps ça prend.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

// MARK: - « La prochaine échéance »

struct EcheanceWidgetView: View {
    @Environment(\.widgetFamily) private var famille
    let contenu: ContenuEcheance

    private var rien: Bool { (contenu.titre ?? "").isEmpty }
    private var titre: String { rien ? "Aucune date en vue. Profitez-en." : contenu.titre! }
    private var quand: String {
        rien ? "À FAIRE" : (contenu.enClair ?? "").uppercased(with: Locale(identifier: "fr_BE"))
    }

    var body: some View {
        dessin.widgetURL(lien("a-faire"))
    }

    @ViewBuilder
    private var dessin: some View {
        switch famille {
        case .accessoryInline:
            Text(rien ? titre : "\(contenu.enClair ?? "") : \(titre)")
        case .accessoryRectangular:
            Verrouille(signe: quand, titre: titre)
        case .systemSmall:
            VStack(alignment: .leading, spacing: 5) {
                if !rien { feuille }
                Spacer(minLength: 0)
                if rien { Signe(quand) }
                Text(titre)
                    .font(Journal.titre(15))
                    .foregroundStyle(Journal.encre)
                    .lineLimit(4)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .widgetBackground(Journal.papier)
        default:
            HStack(spacing: 14) {
                if !rien { feuille }
                VStack(alignment: .leading, spacing: 3) {
                    Signe(quand)
                    Text(titre)
                        .font(Journal.titre(19))
                        .foregroundStyle(Journal.encre)
                        .lineLimit(4)
                        .minimumScaleFactor(0.85)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .widgetBackground(Journal.papier)
        }
    }

    /// La feuille du calendrier : « DÉC. 31 », « JANV. vers la fin ».
    private var feuille: some View {
        let jour = contenu.jour ?? ""
        return VStack(spacing: 0) {
            Text(contenu.mois ?? "")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(Journal.surRouge)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 2.5)
                .background(Journal.rouge)
            Text(jour)
                .font(Journal.titre(jour.count <= 2 ? 23 : 12))
                .foregroundStyle(Journal.rouge)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 56, height: 54)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Journal.rouge, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(contenu.enClair ?? "")
    }
}

struct EcheanceWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "EcheanceWidget", provider: DepotProvider<ContenuEcheance>()) {
            EcheanceWidgetView(contenu: $0.contenu)
        }
        .configurationDisplayName("La prochaine échéance")
        .description("La date à ne pas rater, et le geste à faire.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

// MARK: - « Un dossier suivi »

struct DossierWidgetView: View {
    @Environment(\.widgetFamily) private var famille
    let contenu: ContenuDossier

    private var nom: String {
        contenu.nom.flatMap { $0.isEmpty ? nil : $0 }
            ?? "Suivez un dossier dans l’app, il s’affichera ici."
    }
    private var compteur: String { contenu.compteur ?? "" }
    private var legende: String { contenu.legende ?? "" }
    private var fait: String { contenu.fait ?? "" }

    var body: some View {
        dessin.widgetURL(lien(contenu.id.map { "dossier/\($0)" } ?? "dossier"))
    }

    @ViewBuilder
    private var dessin: some View {
        switch famille {
        case .accessoryRectangular:
            Verrouille(
                signe: "DOSSIER SUIVI", titre: nom,
                suite: compteur.isEmpty ? fait : "\(compteur) \(legende)")
        default:
            VStack(alignment: .leading, spacing: 3) {
                Signe(famille == .systemSmall ? "DOSSIER SUIVI" : contenu.signe)
                Text(nom)
                    .font(Journal.titre(17))
                    .foregroundStyle(Journal.encre)
                    .lineLimit(famille == .systemSmall ? 3 : 2)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 0)
                if !compteur.isEmpty {
                    if famille == .systemSmall {
                        chiffre
                        texteLegende
                    } else {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            chiffre
                            texteLegende
                        }
                    }
                }
                if !fait.isEmpty && (compteur.isEmpty || famille != .systemSmall) {
                    Text(fait)
                        .font(Journal.titre(13))
                        .foregroundStyle(Journal.encre)
                        .lineLimit(compteur.isEmpty ? 4 : 2)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .widgetBackground(Journal.papier)
        }
    }

    private var chiffre: some View {
        Text(compteur)
            .font(Journal.titre(32))
            .foregroundStyle(Journal.rouge)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .widgetAccentable()
    }

    private var texteLegende: some View {
        Text(legende).font(.system(size: 11.5)).foregroundStyle(Journal.pale).lineLimit(2)
    }
}

struct DossierWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DossierWidget", provider: DepotProvider<ContenuDossier>()) {
            DossierWidgetView(contenu: $0.contenu)
        }
        .configurationDisplayName("Un dossier suivi")
        .description("Son chiffre du moment, ou son dernier fait.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}
