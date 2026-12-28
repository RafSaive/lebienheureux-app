import SwiftUI

/// La feuille du Labo : où mène le lien et ce qui en est parti, ou ce que la
/// photo racontait. Mêmes phrases que `lib/screens/labo_screen.dart`.
struct PartagerView: View {
  @ObservedObject var partage: Partage
  let fermer: () -> Void

  @State private var copie = false

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          switch partage.etat {
          case .lecture:
            ProgressView().frame(maxWidth: .infinity).padding(.top, 60)
          case .lien(let lien):
            resultat(lien)
          case .photo(let photo):
            resultat(photo)
          case .rien(let raison):
            Text(raison).font(Journal.titre(20)).foregroundStyle(Journal.encre)
            note("Le Labo nettoie les liens et retire le lieu des photos.")
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
      }
      .background(Journal.papier.ignoresSafeArea())
      .navigationTitle("Le Labo")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) { Button("Terminé", action: fermer) }
      }
    }
    .tint(Journal.rouge)
  }

  // MARK: Un lien

  @ViewBuilder
  private func resultat(_ lien: LienNettoye) -> some View {
    encart {
      Text("CE LIEN MÈNE À").font(.caption.weight(.semibold)).foregroundStyle(Journal.rouge)
      Text(lien.site).font(Journal.titre(27)).foregroundStyle(Journal.encre)
      Text(lien.propre.absoluteString)
        .font(.footnote).foregroundStyle(Journal.pale).textSelection(.enabled)
      if lien.propre.scheme == "http" {
        Text("Connexion non chiffrée : n’y tapez ni mot de passe, ni numéro de carte.")
          .font(.footnote).foregroundStyle(Journal.rouge)
      }
    }

    if lien.raccourci {
      texte(
        "C’est un lien raccourci : la vraie destination est cachée derrière. Pour la connaître, "
          + "le Labo doit demander à \(lien.site), qui verra passer la demande.")
      Button(partage.demande ? "Je demande…" : "Montrer la vraie adresse") {
        Task { await partage.deplier(lien) }
      }
      .buttonStyle(.bordered)
      .disabled(partage.demande)
      if let erreur = partage.erreur { note(erreur) }
    }

    ForEach(lien.notes, id: \.self) { texte($0) }
    if !lien.retires.isEmpty {
      Text("Retiré du lien").font(Journal.titre(19)).foregroundStyle(Journal.encre)
      ForEach(lien.retires, id: \.nom) { traceur in
        (Text("\(traceur.nom), \(traceur.qui). ").bold() + Text(traceur.explication))
          .font(.subheadline).foregroundStyle(Journal.encre)
      }
    } else if !lien.raccourci {
      texte("Aucun mouchard connu dans ce lien.")
    }
    ForEach(lien.gardes, id: \.nom) { note("« \($0.nom) » reste : \($0.role).") }
    if !lien.inconnus.isEmpty {
      note(
        "Laissé en place, faute de savoir à quoi ça sert : "
          + lien.inconnus.joined(separator: ", ") + ".")
    }

    Button {
      UIPasteboard.general.url = lien.propre
      copie = true
    } label: {
      Label(
        copie ? "Lien propre copié" : lien.change ? "Copier le lien propre" : "Copier",
        systemImage: copie ? "checkmark" : "doc.on.doc"
      )
      .frame(maxWidth: .infinity)
    }
    .buttonStyle(.borderedProminent)
    .controlSize(.large)
    ShareLink(item: lien.propre) {
      Label("Partager", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity)
    }
    .buttonStyle(.bordered)
    .controlSize(.large)

    note(
      "Le Labo dit où mène un lien, jamais s’il est sûr. Lisez bien le nom du site avant "
        + "d’ouvrir.")
  }

  // MARK: Une photo

  @ViewBuilder
  private func resultat(_ photo: PhotoPropre) -> some View {
    AsyncImage(url: photo.fichier) { image in
      image.resizable().scaledToFit()
    } placeholder: {
      ProgressView()
    }
    .frame(maxWidth: .infinity, maxHeight: 260)
    .accessibilityHidden(true)
    encart {
      Text(photo.constat).font(.subheadline).foregroundStyle(Journal.encre)
    }
    ShareLink(item: photo.fichier) {
      Label("Partager la photo propre", systemImage: "square.and.arrow.up")
        .frame(maxWidth: .infinity)
    }
    .buttonStyle(.borderedProminent)
    .controlSize(.large)
    note(
      "Le Labo efface les données EXIF de la copie : ces notes invisibles disent où, quand et "
        + "avec quoi une photo a été prise. L’original ne bouge pas, et rien ne quitte ce "
        + "téléphone.")
  }

  // MARK: Morceaux

  private func texte(_ phrase: String) -> some View {
    Text(phrase).font(.subheadline).foregroundStyle(Journal.encre)
  }

  private func note(_ phrase: String) -> some View {
    Text(phrase).font(.footnote).foregroundStyle(Journal.pale)
  }

  private func encart<C: View>(@ViewBuilder _ contenu: () -> C) -> some View {
    VStack(alignment: .leading, spacing: 6, content: contenu)
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(16)
      .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Journal.filet, lineWidth: 1))
  }
}
