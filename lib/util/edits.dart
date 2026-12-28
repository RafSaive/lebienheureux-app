import 'html_text.dart';

/// Une correction datée et numérotée, comme la rédaction les écrit en tête
/// d'article : « EDIT 1 · 22 déc. à 15:42 : correction, … ».
typedef Edit = ({String entete, String texte});

final _edit = RegExp(
  r'<p[^>]*>\s*(?:<em>\s*)?<(strong|b)>\s*(EDIT\b[^<]*)</\1>(.*?)</p>',
  dotAll: true,
);
final _deuxPoints = RegExp(r'^[\s :]+');

/// Les EDIT d'un article, du plus récent au plus ancien (ordre de la page).
/// Les corrections d'orthographe n'en ont pas : elles ne comptent pas.
List<Edit> lireEdits(String html) => [
  for (final m in _edit.allMatches(html))
    (
      entete: htmlToPlainText(m.group(2)!).replaceAll(RegExp(r'[\s:]+$'), ''),
      texte: htmlToPlainText(m.group(3)!).replaceFirst(_deuxPoints, ''),
    ),
];
