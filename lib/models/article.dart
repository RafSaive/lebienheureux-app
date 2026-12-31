import '../util/html_text.dart';

class Article {
  Article({
    required this.id,
    required this.title,
    required this.excerpt,
    required this.contentHtml,
    required this.link,
    required this.date,
    this.mark = '',
    this.imageUrl,
    this.thumbUrl,
    this.imageCredit = '',
    this.imageAlt = '',
    this.categories = const [],
    this.categoryIds = const [],
    this.tagIds = const [],
    this.uneFin,
    DateTime? modified,
  }) : modified = modified ?? date;

  final int id;

  /// Titre sans le pictogramme de tête.
  final String title;

  /// Pictogramme de tête du titre (« 🛰️ »), affiché devant la rubrique.
  final String mark;
  final String excerpt;
  final String contentHtml;
  final String link;
  final DateTime date;

  /// Grande image (format « une » du site).
  final String? imageUrl;

  /// Image réduite pour les listes.
  final String? thumbUrl;
  final String imageCredit;
  final String imageAlt;
  final List<String> categories;
  final List<int> categoryIds;
  final List<int> tagIds;

  /// Dernière modification sur le site.
  final DateTime modified;

  /// Jusqu'à quand la rédaction garde cet article à la une, si elle l'a épinglé.
  final DateTime? uneFin;

  /// Article connu par son seul titre (index des archives) : son texte est
  /// demandé au site quand on l'ouvre.
  bool get sansTexte => contentHtml.isEmpty;

  /// Suite d'une affaire déjà racontée : « Mise à jour : … ».
  bool get estUneSuite => title.toLowerCase().startsWith('mise à jour');

  /// L'auteur de la photo, sans la légende : « © NASA (domaine public) ». Sans
  /// ©, la légende entière.
  String get imageAuteur =>
      imageCredit.substring(imageCredit.indexOf('©').clamp(0, 1 << 30));

  /// Le rendez-vous de 21 h : « Il est 21h, le bric-à-brac du 23 décembre ».
  bool get estBricABrac => title.toLowerCase().contains('bric-à-brac');

  String? get rubrique => categories.isEmpty ? null : categories.first;

  /// Durée de lecture estimée, comme « ≈ 3 min de lecture » sur le site.
  late final int readingMinutes = dureeLecture.ceil().clamp(1, 999);

  /// La même en minutes et décimales, pour composer une pause.
  late final double dureeLecture = _mots / 220;

  /// Lu à voix haute : 206 mots par minute, mesurés sur 132 lectures du
  /// journal.
  late final double dureeEcoute = _mots / 206;

  late final int _mots = htmlToPlainText(contentHtml).split(' ').length;

  /// Construit un article depuis un objet `post` de l'API REST WordPress
  /// (appelée avec `_embed`).
  ///
  /// Dans l'index des archives, les rubriques n'arrivent que par leur numéro :
  /// [rubriques] donne alors leur nom.
  factory Article.fromWp(
    Map<String, dynamic> json, {
    Map<int, String> rubriques = const {},
  }) {
    final embedded = json['_embedded'] as Map<String, dynamic>? ?? const {};
    final media = _firstMap(embedded['wp:featuredmedia']);
    final (mark, title) = splitLeadingMark(
      htmlToPlainText(_rendered(json['title'])),
    );
    final categoryIds = _ids(json['categories']);
    final noms = _categoryNames(embedded['wp:term']);
    return Article(
      id: json['id'] as int,
      title: title,
      mark: mark,
      excerpt: htmlToPlainText(_rendered(json['excerpt'])),
      contentHtml: _rendered(json['content']),
      link: json['link'] as String? ?? '',
      date:
          DateTime.tryParse('${json['date_gmt']}Z') ??
          DateTime.tryParse(json['date'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      imageUrl: _sizeUrl(media, const ['lbn_une', 'large', 'full']),
      thumbUrl: _sizeUrl(media, const ['lbn_cote', 'medium_large', 'large']),
      imageCredit: htmlToPlainText(_rendered(media?['caption'])),
      imageAlt: media?['alt_text'] as String? ?? '',
      categories: noms.isNotEmpty
          ? noms
          : [for (final id in categoryIds) ?rubriques[id]],
      categoryIds: categoryIds,
      tagIds: _ids(json['tags']),
      modified: DateTime.tryParse('${json['modified_gmt']}Z'),
      uneFin: _uneFin(json['meta']),
    );
  }

  factory Article.fromJson(Map<String, dynamic> json) => Article(
    id: json['id'] as int,
    title: json['title'] as String,
    mark: json['mark'] as String? ?? '',
    excerpt: json['excerpt'] as String? ?? '',
    contentHtml: json['contentHtml'] as String? ?? '',
    link: json['link'] as String? ?? '',
    date: DateTime.parse(json['date'] as String),
    imageUrl: json['imageUrl'] as String?,
    thumbUrl: json['thumbUrl'] as String?,
    imageCredit: json['imageCredit'] as String? ?? '',
    imageAlt: json['imageAlt'] as String? ?? '',
    categories: (json['categories'] as List? ?? const []).cast<String>(),
    categoryIds: _ids(json['categoryIds']),
    tagIds: _ids(json['tagIds']),
    modified: DateTime.tryParse(json['modified'] as String? ?? ''),
    uneFin: DateTime.tryParse(json['uneFin'] as String? ?? ''),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'mark': mark,
    'excerpt': excerpt,
    'contentHtml': contentHtml,
    'link': link,
    'date': date.toUtc().toIso8601String(),
    'imageUrl': imageUrl,
    'thumbUrl': thumbUrl,
    'imageCredit': imageCredit,
    'imageAlt': imageAlt,
    'categories': categories,
    'categoryIds': categoryIds,
    'tagIds': tagIds,
    'modified': modified.toUtc().toIso8601String(),
    'uneFin': ?uneFin?.toUtc().toIso8601String(),
  };

  static List<int> _ids(Object? list) =>
      list is List ? list.whereType<int>().toList() : const [];

  /// « Garder à la une » : le thème du site note le début (secondes Unix)
  /// et la durée en heures.
  static DateTime? _uneFin(Object? meta) {
    if (meta is! Map) return null;
    final heures = num.tryParse('${meta['lbn_une_heures']}') ?? 0;
    final debut = num.tryParse('${meta['lbn_une_debut']}') ?? 0;
    if (heures <= 0 || debut <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(
      (debut * 1000 + heures * 3600000).round(),
      isUtc: true,
    );
  }

  static String _rendered(Object? field) =>
      field is Map ? (field['rendered'] as String? ?? '') : '';

  static Map<String, dynamic>? _firstMap(Object? list) =>
      list is List && list.isNotEmpty && list.first is Map<String, dynamic>
      ? list.first as Map<String, dynamic>
      : null;

  static String? _sizeUrl(Map<String, dynamic>? media, List<String> order) {
    if (media == null) return null;
    final sizes = (media['media_details'] as Map?)?['sizes'] as Map?;
    for (final key in order) {
      final url = (sizes?[key] as Map?)?['source_url'] as String?;
      if (url != null) return url;
    }
    return media['source_url'] as String?;
  }

  /// `wp:term` est une liste de listes : catégories d'abord, puis étiquettes.
  /// Comme sur le site, un dossier ne sert pas de rubrique : il passe après.
  static List<String> _categoryNames(Object? terms) {
    if (terms is! List) return const [];
    final rubriques = <String>[];
    final dossiers = <String>[];
    for (final group in terms) {
      if (group is! List) continue;
      for (final term in group) {
        if (term is Map && term['taxonomy'] == 'category') {
          final lien = term['link'] as String? ?? '';
          (lien.contains('/dossiers/') ? dossiers : rubriques).add(
            decodeEntities(term['name'] as String? ?? ''),
          );
        }
      }
    }
    return [...rubriques, ...dossiers];
  }
}
