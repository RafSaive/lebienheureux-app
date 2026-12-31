import SwiftUI

// Papier, encres et caractères du journal, partagés par les widgets et le menu
// Partager. Mêmes couleurs que `lib/theme.dart`.

enum Journal {
    static let papier = tirage(jour: 0xFAF8F3, nuit: 0x1B1916)
    static let noir = tirage(jour: 0x000000, nuit: 0xEFE8DA)
    static let encre = tirage(jour: 0x101828, nuit: 0xF7F1E5)
    static let pale = tirage(jour: 0x5F6675, nuit: 0xADA595)
    static let rouge = tirage(jour: 0xA70003, nuit: 0xF0A08F)
    static let surRouge = tirage(jour: 0xFAF8F3, nuit: 0x1B1916)
    static let filet = tirage(jour: 0xD1D5DC, nuit: 0x454037)

    static func titre(_ taille: CGFloat) -> Font {
        .custom("CrimsonText-SemiBold", size: taille, relativeTo: .headline)
    }

    static let signe = Font.system(size: 9.5, weight: .regular)

    /// L'édition de nuit suit le réglage de l'iPhone (`lib/theme.dart`).
    private static func tirage(jour: UInt32, nuit: UInt32) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? couleur(nuit) : couleur(jour) })
    }

    private static func couleur(_ rvb: UInt32) -> UIColor {
        UIColor(
            red: CGFloat(rvb >> 16 & 0xFF) / 255, green: CGFloat(rvb >> 8 & 0xFF) / 255,
            blue: CGFloat(rvb & 0xFF) / 255, alpha: 1)
    }
}
