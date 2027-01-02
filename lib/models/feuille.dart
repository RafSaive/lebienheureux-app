/// Un lien direct n'a pas de voisins. Les rubriques et les dossiers gardent
/// leur ordre, sans fin de numéro.
enum Feuille {
  lien,
  liste,
  numero,
  pli,
  pause;

  bool get aUneDer => this == numero || this == pli || this == pause;
}
