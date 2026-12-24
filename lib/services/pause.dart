import '../models/article.dart';
import '../state/horloge.dart';
import '../util/dates.dart';

/// Une pause : quelques articles, une durée, et une fin.
class Pause {
  const Pause({
    required this.minutes,
    required this.articles,
    this.enEcoute = false,
  });

  /// Le temps demandé : 2, 5 ou 10 minutes.
  final int minutes;
  final List<Article> articles;

  /// Comptée en temps d'écoute plutôt qu'en temps de lecture.
  final bool enEcoute;

  /// Le temps réel, arrondi.
  int get duree => enEcoute ? dureeEcoute : _somme((a) => a.dureeLecture);
  int get dureeEcoute => _somme((a) => a.dureeEcoute);

  int _somme(double Function(Article) duree) =>
      articles.fold(0.0, (s, a) => s + duree(a)).round().clamp(1, 99);

  /// « Trois articles, cinq minutes », pour le widget.
  String get annonce {
    if (articles.isEmpty) return 'Tout est lu. Bonne pause.';
    final n = articles.length;
    final phrase =
        '${enLettres(n)} article${n > 1 ? 's' : ''}, '
        '${enLettres(duree, feminin: true)} minute${duree > 1 ? 's' : ''}';
    return phrase[0].toUpperCase() + phrase.substring(1);
  }

  static const choix = [2, 5, 10];

  /// La règle, telle qu'elle est écrite dans l'app.
  static const regle =
      'D’abord la une, si elle tient dans votre temps ; le soir, le '
      'bric-à-brac de 21 h. Ensuite ce qui touche vos appareils et les '
      'dossiers que vous suivez. Enfin le plus récent que vous n’avez pas '
      'encore ouvert. Personne ne calcule votre profil : tout se décide sur '
      'ce téléphone.';
}

/// Compose la pause à partir des articles récents.
///
/// [concerne] dit si un article touche un appareil coché ou un dossier suivi ;
/// [enEcoute] compte le temps à l'oreille, pour le grand confort.
Pause composerPause({
  required int minutes,
  required List<Article> recents,
  required DateTime maintenant,
  Set<int> ouverts = const {},
  bool Function(Article)? concerne,
  bool enEcoute = false,
}) {
  double duree(Article a) => enEcoute ? a.dureeEcoute : a.dureeLecture;
  final moment = Moment.de(maintenant);
  final une = articleDeUne(recents, maintenant);

  int priorite(Article a) {
    if (moment == Moment.nuit && a.estBricABrac) return 0;
    if (a.id == une?.id) return 1;
    if (concerne?.call(a) ?? false) return 2;
    // À midi, la pause est plutôt pratique.
    if (moment == Moment.midi &&
        (a.categoryIds.contains(4) || a.categoryIds.contains(5))) {
      return 3;
    }
    return 4;
  }

  final limite = maintenant.subtract(const Duration(hours: 48));
  // Celui de la veille ne remplace jamais celui du soir.
  final soiree = maintenant.subtract(const Duration(hours: 12));
  final candidats = [
    for (final a in recents)
      if (!ouverts.contains(a.id) &&
          !a.sansTexte &&
          (a.date.isAfter(limite) || a.id == une?.id) &&
          !(a.estBricABrac &&
              (moment != Moment.nuit || a.date.isBefore(soiree))))
        a,
  ];
  candidats.sort((a, b) {
    final p = priorite(a).compareTo(priorite(b));
    return p != 0 ? p : b.date.compareTo(a.date);
  });

  // Un peu de souplesse : personne ne lit au chronomètre.
  final budget = minutes * 1.2;
  final choisis = <Article>[];
  var total = 0.0;
  for (final a in candidats) {
    if (total + duree(a) > budget) continue;
    choisis.add(a);
    total += duree(a);
    if (total >= minutes * 0.85) break;
  }
  // Rien d'assez court : le plus court fera l'affaire.
  if (choisis.isEmpty && candidats.isNotEmpty) {
    choisis.add(candidats.reduce((a, b) => duree(a) <= duree(b) ? a : b));
  }
  return Pause(minutes: minutes, articles: choisis, enEcoute: enEcoute);
}

/// L'article de une : celui que la rédaction a épinglé, sinon le plus récent.
Article? articleDeUne(List<Article> recents, DateTime maintenant) {
  Article? epingle;
  for (final a in recents) {
    final fin = a.uneFin;
    if (fin == null || !fin.isAfter(maintenant)) continue;
    if (epingle == null || fin.isAfter(epingle.uneFin!)) epingle = a;
  }
  return epingle ?? recents.firstOrNull;
}
