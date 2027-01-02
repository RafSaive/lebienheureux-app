import 'package:intl/intl.dart';

/// « 25 OCTOBRE 2026 », comme sous les titres du site.
String signeDate(DateTime d) => DateFormat(
  'd MMMM y',
  'fr_FR',
).format(d.toLocal()).replaceFirst(RegExp(r'^1 '), '1er ').toUpperCase();

/// « DIMANCHE 25 OCTOBRE », en tête des articles.
String kickerDate(DateTime d) => DateFormat(
  'EEEE d MMMM',
  'fr_FR',
).format(d.toLocal()).replaceFirst(' 1 ', ' 1er ').toUpperCase();

/// « Jeudi 24 décembre 2026 », sous la manchette.
String dateLongue(DateTime d) {
  final s = DateFormat(
    'EEEE d MMMM y',
    'fr_FR',
  ).format(d.toLocal()).replaceFirst(' 1 ', ' 1er ');
  return s[0].toUpperCase() + s.substring(1);
}

/// « 24 décembre »
String jourMois(DateTime d) => DateFormat(
  'd MMMM',
  'fr_FR',
).format(d.toLocal()).replaceFirst(RegExp(r'^1 '), '1er ');

/// « 15 h 25 »
String heure(DateTime d) {
  final l = d.toLocal();
  return l.minute == 0
      ? '${l.hour} h'
      : '${l.hour} h ${'${l.minute}'.padLeft(2, '0')}';
}

/// « aujourd'hui », « hier », « samedi », « le 3 décembre ».
String jourRelatif(DateTime d, DateTime maintenant) {
  final a = DateUtilsJour.jour(d.toLocal());
  final b = DateUtilsJour.jour(maintenant.toLocal());
  final ecart = DateUtilsJour.ecart(a, b);
  if (ecart == 0) return 'aujourd’hui';
  if (ecart == 1) return 'hier';
  if (ecart > 1 && ecart < 7) return DateFormat('EEEE', 'fr_FR').format(a);
  return 'le ${jourMois(a)}';
}

/// « Plus tôt aujourd'hui », « Hier, jeudi 24 décembre », « Mercredi 23
/// décembre » : les têtes de chaque journée quand on remonte le journal.
String teteDeJournee(DateTime d, DateTime maintenant) {
  final jour = d.toLocal();
  final ecart = DateUtilsJour.ecart(jour, maintenant.toLocal());
  if (ecart <= 0) return 'Plus tôt aujourd’hui';
  final memeAnnee = jour.year == maintenant.toLocal().year;
  final date = DateFormat(
    memeAnnee ? 'EEEE d MMMM' : 'EEEE d MMMM y',
    'fr_FR',
  ).format(jour).replaceFirst(' 1 ', ' 1er ');
  if (ecart == 1) return 'Hier, $date';
  return date[0].toUpperCase() + date.substring(1);
}

/// Calculs en jours de calendrier, insensibles au changement d'heure.
abstract final class DateUtilsJour {
  static DateTime jour(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Nombre de jours de [a] à [b].
  static int ecart(DateTime a, DateTime b) => DateTime.utc(
    b.year,
    b.month,
    b.day,
  ).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
}

/// Premier jour du journal. Le site compte le numéro I sur deux jours, les 26
/// et 27 août 2026 : le numéro avance ensuite chaque jour, article ou non.
final premierJour = DateTime(2026, 8, 26);

/// Le numéro du journal d'un jour donné, le même que sur la manchette du site.
int numeroDuJour(DateTime d) =>
    DateUtilsJour.ecart(premierJour, d.toLocal()).clamp(1, 1 << 30);

/// 121 → « CXXI », comme sur la manchette du site.
String chiffresRomains(int n) {
  if (n <= 0) return '';
  const table = [
    (1000, 'M'),
    (900, 'CM'),
    (500, 'D'),
    (400, 'CD'),
    (100, 'C'),
    (90, 'XC'),
    (50, 'L'),
    (40, 'XL'),
    (10, 'X'),
    (9, 'IX'),
    (5, 'V'),
    (4, 'IV'),
    (1, 'I'),
  ];
  final s = StringBuffer();
  for (final (valeur, lettres) in table) {
    while (n >= valeur) {
      s.write(lettres);
      n -= valeur;
    }
  }
  return s.toString();
}

/// « trois », « seize », puis les chiffres : « 18 ».
String enLettres(int n, {bool feminin = false}) {
  const mots = [
    'zéro',
    'un',
    'deux',
    'trois',
    'quatre',
    'cinq',
    'six',
    'sept',
    'huit',
    'neuf',
    'dix',
    'onze',
    'douze',
    'treize',
    'quatorze',
    'quinze',
    'seize',
  ];
  if (n == 1 && feminin) return 'une';
  return n >= 0 && n < mots.length ? mots[n] : '$n';
}
