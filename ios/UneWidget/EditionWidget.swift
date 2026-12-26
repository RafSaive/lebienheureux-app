import SwiftUI
import WidgetKit

/// « L'édition du jour » : un bouton, et Estelle parle. Le petit format
/// s'affiche aussi dans CarPlay, à gauche du tableau de bord, sans qu'Apple
/// doive accorder quoi que ce soit.
struct ContenuEdition: Contenu {
    static let cle = "edition"
    static let vide = ContenuEdition(titre: nil, detail: nil, jusqua: nil)
    static let exemple = ContenuEdition(
        titre: "L’édition du 26 décembre", detail: "17 sujets, 45 min", jusqua: nil)

    let titre: String?
    let detail: String?
    /// Moment où l'édition n'est plus proposée, en secondes depuis 1970.
    let jusqua: Double?

    var fin: Date? { jusqua.map(Date.init(timeIntervalSince1970:)) }
}

struct EditionWidgetView: View {
    let contenu: ContenuEdition

    private var titre: String {
        contenu.titre.flatMap { $0.isEmpty ? nil : $0 } ?? "Les derniers articles"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top) {
                Text("À ÉCOUTER")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(Journal.rouge)
                    .widgetAccentable()
                Spacer(minLength: 0)
                bouton
            }
            Spacer(minLength: 0)
            Text(titre)
                .font(Journal.titre(17))
                .foregroundStyle(Journal.encre)
                .lineLimit(3)
                .minimumScaleFactor(0.85)
            Text(contenu.detail ?? "lus par Estelle")
                .font(.system(size: 11.5))
                .foregroundStyle(Journal.pale)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetBackground(Journal.papier)
        .widgetURL(URL(string: "lebienheureux://ecouter?homeWidget")!)
    }

    @ViewBuilder
    private var bouton: some View {
        if #available(iOS 17.0, *) {
            Button(intent: EcouterEdition()) { rond }
                .buttonStyle(.plain)
                .accessibilityLabel("Écouter l’édition")
        } else {
            rond.accessibilityHidden(true)
        }
    }

    private var rond: some View {
        Image(systemName: "play.fill")
            .font(.system(size: 19))
            .foregroundStyle(Journal.surRouge)
            .frame(width: 46, height: 46)
            .background(Circle().fill(Journal.rouge))
            .widgetAccentable()
    }
}

struct EditionWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "EditionWidget", provider: DepotProvider<ContenuEdition>()) {
            EditionWidgetView(contenu: $0.contenu)
        }
        .configurationDisplayName("L’édition à écouter")
        .description("Un bouton, et Estelle vous lit le journal. En voiture aussi.")
        .supportedFamilies([.systemSmall])
    }
}
