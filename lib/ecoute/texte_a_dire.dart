import '../models/article.dart';
import '../util/dates.dart';
import '../util/html_text.dart';
import 'respiration.dart';

/// Prépare un article pour la voix : on dit ce qu'un présentateur dirait.
///
/// Les sources, les légendes et les renvois entre parenthèses sautent, un
/// tableau est annoncé au lieu d'être récité, et les sigles qui coincent
/// passent par un petit lexique de prononciation.
class TexteADire {
  const TexteADire({this.prononciation = const {}});

  /// Ce qui est écrit → ce qu'il faut dire (`assets/donnees/prononciation.json`).
  final Map<String, String> prononciation;

  /// Longueur visée d'un morceau : assez court pour démarrer vite, assez long
  /// pour garder l'intonation d'un paragraphe.
  static const maxMorceau = 420;

  List<String> morceaux(Article a) {
    final textes = [
      '${a.title}.',
      if (a.excerpt.isNotEmpty) a.excerpt,
      ..._paragraphes(a.contentHtml),
    ];
    return [
      for (final t in textes)
        for (final m in _couper(dire(t)))
          if (m.isNotEmpty) m,
    ];
  }

  static bool _soir(DateTime d) => d.hour >= 18 || d.hour < 5;

  /// Les mêmes phrases de liaison, dites par la voix du journal.
  static String liaisonAccueil(DateTime maintenant) =>
      _soir(maintenant) ? 'assets/voix/bonsoir.m4a' : 'assets/voix/bonjour.m4a';
  static const liaisonFin = 'assets/voix/fin.m4a';

  /// Phrase d'accueil d'une écoute de plusieurs articles.
  static String accueil(int nombre, DateTime maintenant) {
    final bonjour = _soir(maintenant) ? 'Bonsoir' : 'Bonjour';
    final articles = nombre == 1 ? 'un article' : '$nombre articles';
    return '$bonjour. Voici votre pause du ${jourMois(maintenant)}, '
        '$articles.';
  }

  static const fin = 'Et puis c’est fini. Bonne fin de pause !';

  List<String> _paragraphes(String html) {
    final sortie = <String>[];
    var reste = html
        .replaceAll(
          RegExp(
            r'<(script|style|iframe)\b[^>]*>.*?</\1>',
            dotAll: true,
            caseSensitive: false,
          ),
          '',
        )
        // Un tableau ne se récite pas : on donne son sujet.
        .replaceAllMapped(
          RegExp(r'<figure[^>]*wp-block-table.*?</figure>', dotAll: true),
          (m) => _annoncerTableau(m.group(0)!),
        )
        .replaceAllMapped(
          RegExp(r'<table.*?</table>', dotAll: true),
          (m) => _annoncerTableau(m.group(0)!),
        )
        // Images, vidéos et messages intégrés, légendes comprises.
        .replaceAll(RegExp(r'<figure.*?</figure>', dotAll: true), '');
    // Les sources se lisent, elles ne s'écoutent pas.
    reste = reste.replaceAll(
      RegExp(
        r'<p[^>]*>\s*(?:<(?:em|i|strong)>\s*)*Sources?\s*:.*?</p>',
        dotAll: true,
      ),
      '',
    );
    // « (on en avait parlé : …) », « (aide de Google) » : une parenthèse qui
    // ne contient qu'un lien, avec ou sans formule d'introduction.
    reste = reste.replaceAll(
      RegExp(r'\s*\((?:[^()<]{0,60})?<a\b[^>]*>[^<]*</a>[^()<]{0,8}\)'),
      '',
    );
    for (final p in htmlToParagraphs(reste)) {
      final texte = p.trim();
      if (texte.isEmpty) continue;
      // Un intertitre ou une puce sans point final : la voix a besoin d'une
      // chute.
      sortie.add(RegExp(r'[.!?…:»]$').hasMatch(texte) ? texte : '$texte.');
    }
    return sortie;
  }

  static String _annoncerTableau(String html) {
    final legende = RegExp(
      r'<figcaption[^>]*>(.*?)</figcaption>',
      dotAll: true,
    ).firstMatch(html);
    final sujet = legende == null ? '' : htmlToPlainText(legende.group(1)!);
    return sujet.isEmpty
        ? '<p>Un tableau complète ce passage, à voir dans l’article.</p>'
        : '<p>Un tableau est à voir dans l’article : $sujet</p>';
  }

  /// Le même texte, tel qu'il se prononce.
  String dire(String texte) {
    var t = texte
        .replaceAll(RegExp('[\u00a0\u202f]'), ' ')
        .replaceAll(_emoji, '')
        .replaceAllMapped(
          // 078 170 170 : un numéro se dicte par groupes.
          RegExp(r'\b0(\d{2,3})[ /.](\d{2,3})[ .](\d{2,3})(?:[ .](\d{2}))?\b'),
          (m) => [
            '0${m.group(1)}',
            m.group(2)!,
            m.group(3)!,
            ?m.group(4),
          ].map((g) => g.split('').join(' ')).join(', '),
        )
        // CVE-2026-45930 : l'année, une pause, puis le numéro.
        .replaceAllMapped(
          RegExp(r'\bCVE[-\u2011](\d{4})[-\u2011](\d+)'),
          (m) => 'CVE ${m.group(1)}, ${m.group(2)}',
        )
        // 12.4.3-4052 : la version, une pause, puis le numéro de fabrication.
        .replaceAllMapped(
          RegExp(r'(\d+(?:\.\d+)+)[-\u2011](?=\d+\b)'),
          (m) => '${m.group(1)}, ',
        )
        // « GPT-6.3 Astra » : une pause entre la version et le nom.
        .replaceAllMapped(_versionPuisNom, (m) => '${m.group(1)}, ')
        .replaceAllMapped(
          // 27.3.1 : des points qui se disent.
          RegExp(r'\b(\d+)\.(\d+)(?:\.(\d+))?(?:\.(\d+))?\b'),
          (m) => [
            m.group(1)!,
            m.group(2)!,
            ?m.group(3),
            ?m.group(4),
          ].join(' point '),
        )
        .replaceAllMapped(
          // 19 h 30, 21h
          RegExp(r'\b(\d{1,2})\s?h(?:\s?(\d{2}))?\b'),
          (m) => m.group(2) == null
              ? '${m.group(1)} heures'
              : '${m.group(1)} heures ${m.group(2)}',
        )
        // 292 000 se lit d'une traite.
        .replaceAllMapped(RegExp(r'(\d) (?=\d{3}\b)'), (m) => m.group(1)!)
        .replaceAllMapped(RegExp(r'(\d)\s?€'), (m) => '${m.group(1)} euros')
        .replaceAllMapped(RegExp(r'(\d)\s?%'), (m) => '${m.group(1)} pour cent')
        .replaceAll(RegExp(r'\bn°\s?'), 'numéro ')
        .replaceAll('≈', 'environ ');
    prononciation.forEach((ecrit, dit) {
      // « .be » se lit au bout d'un nom ; le reste, en mot entier.
      final avant = ecrit.startsWith('.')
          ? r'(?<=[\p{L}\p{N}])'
          : r'(?<![\p{L}\p{N}])';
      t = t.replaceAllMapped(
        RegExp(
          '$avant${RegExp.escape(ecrit)}(?![\\p{L}\\p{N}])',
          unicode: true,
        ),
        (_) => dit,
      );
    });
    return Respiration.respirer(t.replaceAll(RegExp(r'\s+'), ' ').trim());
  }

  /// Coupe un long paragraphe aux fins de phrase.
  static List<String> _couper(String texte) {
    if (texte.length <= maxMorceau) return [texte];
    final phrases = texte.split(
      RegExp(r'(?<=[.!?…])\s+(?=[\p{Lu}«\d])', unicode: true),
    );
    final morceaux = <String>[];
    var courant = '';
    for (final p in phrases) {
      if (courant.isNotEmpty && courant.length + p.length > maxMorceau) {
        morceaux.add(courant);
        courant = p;
      } else {
        courant = courant.isEmpty ? p : '$courant $p';
      }
    }
    if (courant.isNotEmpty) morceaux.add(courant);
    return morceaux;
  }

  static final _versionPuisNom = RegExp(
    r'(\d\.\d+) (?!(?:[KMGT]o|[MG]b(?:ps)?)\b)(?=\p{Lu}\p{Ll})',
    unicode: true,
  );

  static final _emoji = RegExp(
    r'[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0F}\u{200D}\u{2B00}-\u{2BFF}]',
    unicode: true,
  );
}
