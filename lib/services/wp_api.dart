import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../ecoute/edition_lue.dart';
import '../ecoute/enregistrements.dart';
import '../models/article.dart';
import '../models/category.dart';
import '../models/wp_page.dart';

class ApiException implements Exception {
  ApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

class ArticlePage {
  const ArticlePage(this.items, this.totalPages);
  final List<Article> items;
  final int totalPages;
}

/// Client minimal de l'API REST WordPress (`/wp-json/wp/v2`).
class WpApi {
  WpApi({http.Client? client, String apiRoot = AppConfig.apiRoot})
    : _client = client ?? http.Client(),
      _root = Uri.parse(apiRoot);

  final http.Client _client;
  final Uri _root;

  static const _timeout = Duration(seconds: 20);

  /// Articles, du plus récent au plus ancien. Une rubrique inclut ses
  /// sous-rubriques (« Dossiers » ne contient que des sous-rubriques).
  Future<ArticlePage> fetchPosts({
    int page = 1,
    int perPage = AppConfig.perPage,
    int? categoryId,
    String? search,
    DateTime? jour,
    List<int>? ids,
  }) async {
    final uri = _endpoint('posts', {
      // La route « author » est désactivée sur le site : on ne l'embarque pas.
      '_embed': 'wp:featuredmedia,wp:term',
      'page': '$page',
      'per_page': '$perPage',
      ..._dates(jour, jour),
      if (ids != null) ...{'include': ids.join(','), 'orderby': 'include'},
      if (categoryId != null) ...{
        'categories[terms]': '$categoryId',
        'categories[include_children]': '1',
      },
      if (search != null && search.isNotEmpty) 'search': search,
    });
    final res = await _get(uri);

    // WordPress répond 400 quand on demande une page au-delà de la dernière.
    if (res.statusCode == 400 &&
        res.body.contains('rest_post_invalid_page_number')) {
      return ArticlePage(const [], page - 1);
    }
    _check(res);

    final items = _decodeList(res.body, Article.fromWp);
    final totalPages =
        int.tryParse(res.headers['x-wp-totalpages'] ?? '') ??
        (items.length < perPage ? page : page + 1);
    return ArticlePage(items, totalPages);
  }

  /// L'index des archives : titres, dates et étiquettes, sans le texte ni les
  /// images. Cent articles pèsent ainsi moins qu'une photo.
  Future<ArticlePage> fetchIndex({
    int page = 1,
    int perPage = 100,
    int? tagId,
    int? categoryId,
    String? search,
    DateTime? du,
    DateTime? au,
    Map<int, String> rubriques = const {},
  }) async {
    final res = await _get(
      _endpoint('posts', {
        '_fields':
            'id,title,excerpt,date_gmt,modified_gmt,link,categories,tags,meta',
        'page': '$page',
        'per_page': '$perPage',
        ..._dates(du, au),
        'tags': ?tagId?.toString(),
        'categories': ?categoryId?.toString(),
        if (search != null && search.isNotEmpty) 'search': search,
      }),
    );
    if (res.statusCode == 400 &&
        res.body.contains('rest_post_invalid_page_number')) {
      return ArticlePage(const [], page - 1);
    }
    _check(res);
    final items = _decodeList(
      res.body,
      (json) => Article.fromWp(json, rubriques: rubriques),
    );
    return ArticlePage(
      items,
      int.tryParse(res.headers['x-wp-totalpages'] ?? '') ?? page,
    );
  }

  /// Date de dernière modification d'une série d'articles : de quoi savoir
  /// lesquels relire, sans rien télécharger d'autre.
  Future<Map<int, DateTime>> fetchModified(List<int> ids) async {
    if (ids.isEmpty) return const {};
    final res = await _get(
      _endpoint('posts', {
        '_fields': 'id,modified_gmt',
        'include': ids.join(','),
        'per_page': '100',
      }),
    );
    _check(res);
    final entries = _decodeList(res.body, (json) {
      final date = DateTime.tryParse('${json['modified_gmt']}Z');
      return MapEntry(json['id'] as int, date);
    });
    return {for (final e in entries) e.key: ?e.value};
  }

  /// Les lectures déposées par la rédaction pour ces articles, la plus récente
  /// d'abord.
  Future<List<Enregistrement>> fetchEnregistrements(List<int> articles) async {
    final res = await _get(
      _endpoint('media', {
        'parent': articles.join(','),
        'media_type': 'audio',
        'per_page': '100',
        '_fields': 'id,post,source_url,description,media_details',
      }),
    );
    _check(res);
    return [for (final e in _decodeList(res.body, Enregistrement.fromWp)) ?e];
  }

  /// La dernière édition lue déposée par la rédaction.
  Future<EditionLue?> fetchEditionLue() async {
    final res = await _get(
      _endpoint('media', {
        'media_type': 'audio',
        'search': 'Édition lue',
        'orderby': 'date',
        'order': 'desc',
        'per_page': '5',
        '_fields': 'id,source_url,description',
      }),
    );
    _check(res);
    return [for (final e in _decodeList(res.body, EditionLue.fromWp)) ?e]
        .firstOrNull;
  }

  /// Un lien du journal (`https://lebienheureux.be/2026/12/slug/`) ouvre
  /// l'article dans l'app.
  Future<Article?> fetchBySlug(String slug) async {
    final res = await _get(
      _endpoint('posts', {'slug': slug, '_embed': 'wp:featuredmedia,wp:term'}),
    );
    _check(res);
    return _decodeList(res.body, Article.fromWp).firstOrNull;
  }

  /// Bornes d'une recherche par jours, à l'heure du journal.
  static Map<String, String> _dates(DateTime? du, DateTime? au) {
    String jour(DateTime d) =>
        '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
    return {
      if (du != null)
        'after': '${jour(DateTime(du.year, du.month, du.day - 1))}T23:59:59',
      if (au != null)
        'before': '${jour(DateTime(au.year, au.month, au.day + 1))}T00:00:00',
    };
  }

  /// Un article précis (ouvert depuis le widget d'écran d'accueil).
  Future<Article> fetchPost(int id) async {
    final res = await _get(
      _endpoint('posts/$id', {'_embed': 'wp:featuredmedia,wp:term'}),
    );
    _check(res);
    try {
      return Article.fromWp(jsonDecode(res.body) as Map<String, dynamic>);
    } on FormatException {
      throw ApiException('Réponse inattendue du site.');
    } on TypeError {
      throw ApiException('Réponse inattendue du site.');
    }
  }

  /// Toutes les rubriques, y compris celles qui n'ont que des sous-rubriques.
  Future<List<Category>> fetchCategories() async {
    final res = await _get(
      _endpoint('categories', {
        'per_page': '100',
        'hide_empty': 'false',
        'orderby': 'count',
        'order': 'desc',
        '_fields': 'id,name,slug,count,parent,description,meta',
      }),
    );
    _check(res);
    return _decodeList(res.body, Category.fromWp);
  }

  Future<WpPage> fetchPage(String slug) async {
    final res = await _get(
      _endpoint('pages', {'slug': slug, '_fields': 'title,content,link'}),
    );
    _check(res);
    final pages = _decodeList(res.body, WpPage.fromWp);
    if (pages.isEmpty) throw ApiException('Page introuvable.');
    return pages.first;
  }

  Uri _endpoint(String path, Map<String, String> query) =>
      _root.replace(path: '${_root.path}/$path', queryParameters: query);

  Future<http.Response> _get(Uri uri) async {
    try {
      return await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(_timeout);
    } on Exception {
      throw ApiException(
        'Connexion impossible. Vérifiez votre accès internet.',
      );
    }
  }

  void _check(http.Response res) {
    if (res.statusCode != 200) {
      throw ApiException(
        'Le site a répondu avec une erreur (${res.statusCode}).',
      );
    }
  }

  /// Un pare-feu ou une page de maintenance peut renvoyer du HTML au lieu du
  /// JSON attendu : on le signale comme une erreur du site.
  List<T> _decodeList<T>(String body, T Function(Map<String, dynamic>) parse) {
    try {
      return (jsonDecode(body) as List)
          .cast<Map<String, dynamic>>()
          .map(parse)
          .toList();
    } on FormatException {
      throw ApiException('Réponse inattendue du site.');
    } on TypeError {
      throw ApiException('Réponse inattendue du site.');
    }
  }
}
