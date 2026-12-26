import 'package:intl/intl.dart';

import '../util/html_text.dart';

/// Précision d'une date annoncée : un jour, ou un morceau de mois.
enum Precision { jour, debut, milieu, fin, mois }

/// « À faire avant le… » : une date tirée d'un article, avec le geste à faire.
class Echeance {
  const Echeance({
    required this.id,
    required this.titre,
    required this.date,
    required this.precision,
    this.geste = '',
    this.articleId,
    this.lien = '',
    this.appareils = const [],
  });

  final String id;
  final String titre;
  final String geste;

  /// Le jour visé. Pour une date vague, le premier jour où ça peut tomber.
  final DateTime date;
  final Precision precision;
  final int? articleId;
  final String lien;
  final List<String> appareils;

  /// Dernier jour où l'échéance a encore un sens : une date vague court
  /// jusqu'à la fin du mois.
  DateTime get limite => precision == Precision.jour
      ? date
      : DateTime(date.year, date.month + 1, 0);

  bool passee(DateTime maintenant) => DateTime(
    maintenant.year,
    maintenant.month,
    maintenant.day,
  ).isAfter(limite);

  int joursRestants(DateTime maintenant) =>
      DateTime.utc(date.year, date.month, date.day)
          .difference(
            DateTime.utc(maintenant.year, maintenant.month, maintenant.day),
          )
          .inDays;

  /// Le rappel : trois jours avant à 9 h, ou la veille, ou le jour même quand
  /// l'échéance est trop proche. Null s'il est trop tard.
  DateTime? rappel(DateTime maintenant) {
    for (final avance in const [3, 1, 0]) {
      final r = DateTime(date.year, date.month, date.day - avance, 9);
      if (r.isAfter(maintenant)) return r;
    }
    // Date vague déjà entamée : demain matin.
    if (!passee(maintenant) && precision != Precision.jour) {
      return DateTime(maintenant.year, maintenant.month, maintenant.day + 1, 9);
    }
    return null;
  }

  /// « DÉC. » et « 31 », « le mois », « vers la fin »…
  String get mois => DateFormat('MMM', 'fr_FR').format(date).toUpperCase();
  String get jour => switch (precision) {
    Precision.jour => '${date.day}',
    Precision.debut => 'au début',
    Precision.milieu => 'vers le milieu',
    Precision.fin => 'vers la fin',
    Precision.mois => 'le mois',
  };

  /// « avant le 31 décembre », « en janvier », « mi-janvier ».
  String get enClair {
    final m = DateFormat('MMMM', 'fr_FR').format(date);
    return switch (precision) {
      Precision.jour => 'avant le ${date.day == 1 ? '1er' : date.day} $m',
      Precision.debut => 'début $m',
      Precision.milieu => 'mi-$m',
      Precision.fin => 'fin $m',
      Precision.mois => 'en $m',
    };
  }

  /// `2026-12-31`, `2027-01` (le mois), `2027-01-debut`, `-milieu`, `-fin`.
  static (DateTime, Precision)? lireDate(String s) {
    final m = RegExp(r'^(\d{4})-(\d{2})(?:-(\d{2}|debut|milieu|fin))?$')
        .firstMatch(s.trim());
    if (m == null) return null;
    final a = int.parse(m.group(1)!);
    final mois = int.parse(m.group(2)!);
    return switch (m.group(3)) {
      null => (DateTime(a, mois), Precision.mois),
      'debut' => (DateTime(a, mois), Precision.debut),
      'milieu' => (DateTime(a, mois, 15), Precision.milieu),
      'fin' => (DateTime(a, mois, 25), Precision.fin),
      final jour => (DateTime(a, mois, int.parse(jour)), Precision.jour),
    };
  }

  static Echeance? fromJson(Map<String, dynamic> j) {
    final quand = lireDate(j['quand'] as String? ?? '');
    final titre = j['titre'] as String? ?? '';
    if (quand == null || titre.isEmpty) return null;
    return Echeance(
      id: j['id'] as String? ?? '${j['quand']} $titre',
      titre: titre,
      geste: j['geste'] as String? ?? '',
      date: quand.$1,
      precision: quand.$2,
      articleId: j['article'] as int?,
      lien: j['lien'] as String? ?? '',
      appareils: (j['appareils'] as List? ?? const []).cast<String>(),
    );
  }

  static const _mois = [
    'janvier',
    'février',
    'mars',
    'avril',
    'mai',
    'juin',
    'juillet',
    'août',
    'septembre',
    'octobre',
    'novembre',
    'décembre',
  ];

  /// La page « À faire avant le… » du site, si la rédaction en tient une :
  /// une liste dont chaque ligne commence par la date en gras.
  ///
  /// `<li><strong>31 décembre 2026</strong> : Copilot, se connecter. Le
  /// geste à faire. (<a href="…">lire</a>)</li>`
  static List<Echeance> lirePage(String html) {
    final lignes = RegExp(
      r'<li[^>]*>\s*<(?:strong|b)>(.*?)</(?:strong|b)>(.*?)</li>',
      dotAll: true,
    );
    final trouvees = <Echeance>[];
    for (final m in lignes.allMatches(html)) {
      final quand = _enFrancais(htmlToPlainText(m.group(1)!));
      if (quand == null) continue;
      final reste = m.group(2)!;
      final lien = RegExp(r'href="([^"]+)"').firstMatch(reste)?.group(1) ?? '';
      final texte = htmlToPlainText(
        reste.replaceAll(
          RegExp(r'\(?\s*<a [^>]*>.*?</a>\s*\)?', dotAll: true),
          '',
        ),
      ).replaceFirst(RegExp(r'^[\s :]+'), '');
      if (texte.isEmpty) continue;
      final point = texte.indexOf('. ');
      final titre = point < 0 ? texte : texte.substring(0, point);
      trouvees.add(
        Echeance(
          id: lien.isNotEmpty ? lien : titre,
          titre: titre.replaceFirst(RegExp(r'\.$'), ''),
          geste: point < 0 ? '' : texte.substring(point + 2).trim(),
          date: quand.$1,
          precision: quand.$2,
          lien: lien,
        ),
      );
    }
    return trouvees;
  }

  static (DateTime, Precision)? _enFrancais(String s) {
    final m = RegExp(
      '(?:(\\d{1,2})(?:er)?\\s+|(début|mi|fin)[\\s-]+)?(${_mois.join('|')})'
      '\\s+(\\d{4})',
      caseSensitive: false,
    ).firstMatch(s.toLowerCase());
    if (m == null) return null;
    final mois = _mois.indexOf(m.group(3)!) + 1;
    final annee = int.parse(m.group(4)!);
    if (m.group(1) case final jour?) {
      return (DateTime(annee, mois, int.parse(jour)), Precision.jour);
    }
    return switch (m.group(2)) {
      'début' => (DateTime(annee, mois), Precision.debut),
      'mi' => (DateTime(annee, mois, 15), Precision.milieu),
      'fin' => (DateTime(annee, mois, 25), Precision.fin),
      _ => (DateTime(annee, mois), Precision.mois),
    };
  }
}
