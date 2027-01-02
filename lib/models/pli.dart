import '../models/article.dart';
import '../services/pause.dart';
import '../util/dates.dart';

typedef ChoixPli = ({String titre, String repere, List<Article> articles});

/// Un exemplaire daté. Les corrections gardent leur date de parution.
/// L'heure de visite reste ici, même quand le réseau revient.
class Pli {
  Pli(List<Article> flux, DateTime maintenant, DateTime? visite) {
    final ids = <int>{};
    final recents = flux.where((a) => ids.add(a.id)).toList();
    une = articleDeUne(recents, maintenant)!;
    jour = DateUtilsJour.jour(recents.first.date.toLocal());
    bool memeJour(DateTime d) => DateUtilsJour.jour(d.toLocal()) == jour;
    final numero = List<Article>.unmodifiable(
      recents.where((a) => memeJour(a.date)),
    );
    aujourdHui = memeJour(maintenant);
    final retour =
        aujourdHui &&
        visite != null &&
        memeJour(visite) &&
        !visite.isAfter(maintenant);
    ChoixPli depuis(DateTime date, String titre) => (
      titre: titre,
      repere: 'Depuis ${heure(date)}',
      articles: List<Article>.unmodifiable(
        numero.where((a) => a.date.isAfter(date)),
      ),
    );
    complet = (
      titre: 'Toute la journée',
      repere: 'Toute la journée',
      articles: numero,
    );
    premier = retour ? depuis(visite, 'Depuis ma visite') : complet;
    // Chaque heure découpe un préfixe de la même liste chronologique.
    final tailles = <int>{0};
    final choix = [
      if (retour && premier.articles.length != numero.length) premier,
      for (final heure in [12, 17])
        if (!aujourdHui || maintenant.hour >= heure)
          depuis(
            DateTime(jour.year, jour.month, jour.day, heure),
            heure == 12 ? 'Depuis midi' : 'Depuis 17 h',
          ),
    ];
    options = [
      for (final c in choix)
        if (c.articles.length < numero.length && tailles.add(c.articles.length))
          c,
      complet,
    ];
    if (premier.articles.length == numero.length) premier = complet;
  }

  late final Article une;
  late final DateTime jour;
  late final bool aujourdHui;
  late final ChoixPli complet;
  late ChoixPli premier;
  late final List<ChoixPli> options;

  String get annonce {
    final n = premier.articles.length;
    final journee =
        '${titres(complet.articles.length)} '
        '${aujourdHui ? 'aujourd’hui' : 'du ${jourMois(jour)}'}';
    if (premier == complet) return journee;
    return n == 0
        ? 'À jour · $journee'
        : '${titres(n)} ${premier.repere.toLowerCase()}';
  }
}

String titres(int n) => n == 1 ? '1 titre' : '$n titres';
