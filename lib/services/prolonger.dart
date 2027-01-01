import '../models/article.dart';
import 'liens.dart';

/// Pourquoi cet article est proposé à la fin d'une lecture.
enum RaisonSuite {
  memeDossier('Le même dossier'),
  cite('Cité dans l’article'),
  memeSujet('Sur le même sujet'),
  memeRubrique('Même rubrique');

  const RaisonSuite(this.libelle);
  final String libelle;
}

typedef Suggestion = ({Article article, RaisonSuite raison});

final _lienHtml = RegExp(r'''href=["']([^"']+)["']''', caseSensitive: false);

/// Slugs des articles du journal cités dans le texte de [article].
List<String> slugsCites(Article article) {
  final soi = _slugDe(article.link);
  final trouves = <String>[];
  final vus = <String>{?soi};
  for (final m in _lienHtml.allMatches(article.contentHtml)) {
    final uri = Uri.tryParse(m.group(1)!);
    if (uri == null) continue;
    final slug = CibleInterne.lire(uri)?.article;
    if (slug != null && vus.add(slug)) trouves.add(slug);
  }
  return trouves;
}

String? _slugDe(String lien) {
  final uri = Uri.tryParse(lien);
  return uri == null ? null : CibleInterne.lire(uri)?.article;
}

/// Choisit jusqu'à [max] articles pour prolonger la lecture, sans rien envoyer
/// au site : même dossier, cité dans le texte, même sujet, même rubrique.
/// Les articles non encore lus passent devant.
List<Suggestion> choisirProlongements({
  required Article article,
  required Iterable<Article> connus,
  required Set<int> ouverts,
  int? dossierId,
  Set<int> exclus = const {},
  int max = 3,
}) {
  final candidats = <int, Article>{};
  for (final a in connus) {
    if (a.id != article.id && !exclus.contains(a.id) && !a.sansTexte) {
      candidats.putIfAbsent(a.id, () => a);
    }
  }
  if (candidats.isEmpty || max <= 0) return const [];

  List<Article> trier(Iterable<Article> liste) => liste.toList()
    ..sort((a, b) {
      final luA = ouverts.contains(a.id) ? 1 : 0;
      final luB = ouverts.contains(b.id) ? 1 : 0;
      if (luA != luB) return luA.compareTo(luB);
      return b.date.compareTo(a.date);
    });

  final slugs = slugsCites(article).toSet();
  final rubriques = {
    for (final id in article.categoryIds)
      if (id != dossierId) id,
  };
  final etiquettes = article.tagIds.toSet();

  final sources = <(RaisonSuite, List<Article>)>[
    if (dossierId != null)
      (
        RaisonSuite.memeDossier,
        trier(candidats.values.where((a) => a.categoryIds.contains(dossierId))),
      ),
    if (slugs.isNotEmpty)
      (
        RaisonSuite.cite,
        trier(candidats.values.where((a) => slugs.contains(_slugDe(a.link)))),
      ),
    if (etiquettes.isNotEmpty)
      (
        RaisonSuite.memeSujet,
        trier(candidats.values.where((a) => a.tagIds.any(etiquettes.contains))),
      ),
    if (rubriques.isNotEmpty)
      (
        RaisonSuite.memeRubrique,
        trier(
          candidats.values.where((a) => a.categoryIds.any(rubriques.contains)),
        ),
      ),
  ];

  final pris = <int>{};
  final resultat = <Suggestion>[];

  void prendre(
    RaisonSuite raison,
    List<Article> liste, {
    required bool unSeul,
  }) {
    for (final a in liste) {
      if (resultat.length >= max) return;
      if (!pris.add(a.id)) continue;
      resultat.add((article: a, raison: raison));
      if (unSeul) return;
    }
  }

  // Un de chaque famille d'abord, pour varier les angles.
  for (final (raison, liste) in sources) {
    prendre(raison, liste, unSeul: true);
  }
  // Puis on complète jusqu'à trois si nécessaire.
  for (final (raison, liste) in sources) {
    prendre(raison, liste, unSeul: false);
  }
  return resultat;
}
