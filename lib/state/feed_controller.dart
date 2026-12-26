import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../config.dart';
import '../models/article.dart';
import '../services/local_store.dart';
import '../services/wp_api.dart';

/// Une liste d'articles paginée : la une, une rubrique ou une recherche.
/// Avec une [cacheKey], la première page est gardée pour s'afficher
/// immédiatement au prochain lancement et servir hors-ligne.
class FeedController extends ChangeNotifier {
  FeedController(
    this._api,
    this._store, {
    this.categoryId,
    this.cacheKey,
    this.perPage = AppConfig.perPage,
  });

  final WpApi _api;
  final LocalStore _store;
  final int? categoryId;
  final String? cacheKey;
  final int perPage;

  List<Article> _articles = const [];
  String _query = '';
  int _page = 0;
  int _totalPages = 1;
  bool _loading = false;
  bool _loadingMore = false;
  bool _suiteEnPanne = false;
  bool _offline = false;
  Future<void>? _depart;
  String? _error;

  // Incrémenté à chaque nouvelle requête de tête : une réponse arrivée après
  // un changement de recherche est ignorée.
  int _generation = 0;

  List<Article> get articles => _articles;
  String get query => _query;
  bool get loading => _loading;
  bool get loadingMore => _loadingMore;

  /// La page suivante n'est pas arrivée : on attend un geste du lecteur.
  bool get suiteEnPanne => _suiteEnPanne;
  bool get offline => _offline;
  String? get error => _error;
  bool get hasMore => _page < _totalPages;
  bool get _cacheable => cacheKey != null && _query.isEmpty;

  /// Affiche le cache puis rafraîchit. Déjà lancé, rend le même départ.
  Future<void> start() => _depart ??= _demarrer();

  Future<void> _demarrer() {
    if (_cacheable) _articles = _store.loadList(cacheKey!);
    return refresh();
  }

  Future<void> refresh() async {
    final generation = ++_generation;
    _loading = true;
    // Une suite encore en route est ignorée : il faudra la redemander.
    _loadingMore = false;
    _suiteEnPanne = false;
    _error = null;
    notifyListeners();

    try {
      final result = await _api.fetchPosts(
        page: 1,
        perPage: perPage,
        categoryId: categoryId,
        search: _query,
      );
      if (generation != _generation) return;
      final suite = _suiteDe(result.items);
      _articles = [...result.items, ...suite];
      if (suite.isEmpty) _page = 1;
      _totalPages = result.totalPages;
      _offline = false;
      if (_cacheable) await _store.saveList(cacheKey!, result.items);
    } on ApiException catch (e) {
      if (generation != _generation) return;
      _suiteEnPanne = true;
      // Le lecteur est loin dans le journal : on ne lui retire rien.
      if (_page > 1) {
        _offline = true;
        return;
      }
      final cached = _cacheable
          ? _store.loadList(cacheKey!)
          : const <Article>[];
      _articles = cached;
      _page = 0;
      _totalPages = 0;
      _offline = cached.isNotEmpty;
      _error = cached.isEmpty ? e.message : null;
    } finally {
      if (generation == _generation) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// Ce qui était déjà déroulé sous la première page, quand elle s'y raccorde.
  /// Sans cela, revenir dans l'app ramènerait le lecteur tout en haut.
  List<Article> _suiteDe(List<Article> tete) {
    if (_page <= 1 || tete.isEmpty) return const [];
    final ids = {for (final a in tete) a.id};
    if (!_articles.any((a) => ids.contains(a.id))) return const [];
    return [
      for (final a in _articles)
        if (!ids.contains(a.id) && !a.date.isAfter(tete.last.date)) a,
    ];
  }

  Future<void> loadMore() async {
    if (_loading || _loadingMore) return;
    // Parti d'une édition gardée, sans réseau : on retente depuis le début.
    if (_page == 0 && _offline) return refresh();
    if (!hasMore) return;
    final generation = _generation;
    _loadingMore = true;
    _suiteEnPanne = false;
    notifyListeners();

    try {
      final result = await _api.fetchPosts(
        page: _page + 1,
        perPage: perPage,
        categoryId: categoryId,
        search: _query,
      );
      if (generation != _generation) return;
      final known = _articles.map((a) => a.id).toSet();
      _articles = [
        ..._articles,
        ...result.items.where((a) => !known.contains(a.id)),
      ];
      _page += 1;
      _totalPages = result.totalPages;
      _offline = false;
    } on ApiException {
      // On garde ce qui est déjà affiché ; un nouveau geste réessaiera.
      if (generation == _generation) _suiteEnPanne = true;
    } finally {
      if (generation == _generation) {
        _loadingMore = false;
        notifyListeners();
      }
    }
  }

  /// L'écran s'est fermé : une réponse encore en route est ignorée.
  @override
  void dispose() {
    _generation++;
    super.dispose();
  }

  Future<void> search(String query) {
    final q = query.trim();
    if (q == _query) return Future.value();
    _query = q;
    _page = 0;
    if (q.isEmpty) {
      _generation++;
      _articles = const [];
      _totalPages = 0;
      _error = null;
      _loading = false;
      notifyListeners();
      return Future.value();
    }
    return refresh();
  }
}
