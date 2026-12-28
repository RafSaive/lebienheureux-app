import SwiftUI
import WidgetKit

// Ce que tous les widgets ont en commun ; les couleurs sont dans `Commun/`.

/// Manchette du journal, soulignée d'un filet noir comme sur le site.
struct Manchette: View {
    let hauteur: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Image("Manchette")
                .resizable()
                .scaledToFit()
                .frame(height: hauteur)
                .foregroundStyle(Journal.noir)
                .accessibilityLabel("Le Bien Heureux")
            Rectangle().fill(Journal.noir).frame(height: 1)
        }
    }
}

extension Image {
    /// Les photos et le capybara gardent leurs couleurs quand le lecteur
    /// teinte son écran d'accueil.
    @ViewBuilder
    func enCouleurs() -> some View {
        if #available(iOSApplicationExtension 18.0, *) {
            widgetAccentedRenderingMode(.fullColor)
        } else {
            self
        }
    }
}

extension View {
    /// Fond du widget : API iOS 17, ou fond et marges classiques avant.
    @ViewBuilder
    func widgetBackground(_ color: Color, padded: Bool = true) -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            containerBackground(color, for: .widget)
        } else if padded {
            padding().background(color)
        } else {
            background(color)
        }
    }
}
