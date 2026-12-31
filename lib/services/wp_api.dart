import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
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

  /// Articles, du plus récent au plus ancien, ou du dernier modifié au premier
  /// avec [parModification]. Une rubrique inclut ses sous-rubriques
  /// (« Dossiers » ne contient que des sous-rubriques).
  Future<ArticlePage> fetchPosts({
    int page = 1,
    int perPage = AppConfig.perPage,
    int? categoryId,
    String? search,
    DateTime? jour,
    bool parModification = false,
  }) async {
    final uri = _endpoint('posts', {
      // La route « author » est désactivée sur le site : on ne l'embarque pas.
      '_embed': 'wp:featuredmedia,wp:term',
      'page': '$page',
      'per_page': '$perPage',
      ..._dates(jour, jour),
      if (parModification) 'orderby': 'modified',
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

  /// Les articles modifiés depuis [jour], du plus récent au plus ancien : la
  /// même liste pour tout le monde. Au téléphone d'y retrouver les articles
  /// déjà lus, sans dire au site lesquels.
  Future<Map<int, DateTime>> fetchModifies(DateTime jour) async {
    final versions = <int, DateTime>{};
    var pages = 1;
    for (var page = 1; page <= pages && page <= 20; page++) {
      final res = await _get(
        _endpoint('posts', {
          '_fields': 'id,modified_gmt',
          'orderby': 'modified',
          'modified_after': '${_jour(jour)}T00:00:00',
          'page': '$page',
          'per_page': '100',
        }),
      );
      if (res.statusCode == 400 &&
          res.body.contains('rest_post_invalid_page_number')) {
        break;
      }
      _check(res);
      pages = int.tryParse(res.headers['x-wp-totalpages'] ?? '') ?? page;
      for (final (id, date) in _decodeList(
        res.body,
        (j) => (j['id'] as int, DateTime.tryParse('${j['modified_gmt']}Z')),
      )) {
        if (date != null) versions.putIfAbsent(id, () => date);
      }
    }
    return versions;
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
    return {
      if (du != null)
        'after': '${_jour(DateTime(du.year, du.month, du.day - 1))}T23:59:59',
      if (au != null)
        'before': '${_jour(DateTime(au.year, au.month, au.day + 1))}T00:00:00',
    };
  }

  static String _jour(DateTime d) =>
      '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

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
