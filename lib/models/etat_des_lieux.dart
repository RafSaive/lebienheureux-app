/// L'état des lieux d'un dossier, tel que la rédaction l'écrit dans la
/// description de la catégorie :
///
/// ```text
/// Un paragraphe d'introduction.
/// ## Où en est-on
/// - Un fait daté.
/// ## Les questions ouvertes
/// - Une question ?
/// _État des lieux mis à jour le 12 décembre 2026_
/// ```
class EtatDesLieux {
  const EtatDesLieux({
    this.intro = '',
    this.faits = const [],
    this.questions = const [],
    this.miseAJour = '',
  });

  final String intro;

  /// « Où en est-on »
  final List<String> faits;

  /// « Les questions ouvertes »
  final List<String> questions;

  /// « État des lieux mis à jour le 12 décembre 2026 »
  final String miseAJour;

  bool get vide => intro.isEmpty && faits.isEmpty && questions.isEmpty;

  factory EtatDesLieux.lire(String description) {
    final intro = <String>[];
    final faits = <String>[];
    final questions = <String>[];
    var miseAJour = '';
    List<String>? section;

    for (final brut in description.split('\n')) {
      final ligne = brut.trim();
      if (ligne.isEmpty) continue;
      if (ligne.startsWith('##')) {
        section = ligne.toLowerCase().contains('question') ? questions : faits;
      } else if (ligne.startsWith('_') && ligne.endsWith('_')) {
        miseAJour = ligne.replaceAll('_', '').trim();
      } else if (ligne.startsWith('- ')) {
        (section ?? faits).add(ligne.substring(2).trim());
      } else if (section == null) {
        intro.add(ligne);
      } else if (section.isNotEmpty) {
        // Suite d'une puce coupée par un retour à la ligne.
        section.last = '${section.last} $ligne';
      }
    }
    return EtatDesLieux(
      intro: intro.join(' '),
      faits: faits,
      questions: questions,
      miseAJour: miseAJour,
    );
  }
}
