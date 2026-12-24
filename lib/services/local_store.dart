import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/article.dart';
import '../models/category.dart';

/// Persistance locale : favoris (lisibles hors-ligne), dernières listes
/// d'articles consultées et mémoire de lecture. Rien de tout ça ne quitte le téléphone.
///
/// Les réglages et les favoris vivent dans les préférences ; les listes
/// d'articles, plus lourdes, dans des fichiers de [dossier] quand il est donné.
class LocalStore {
  LocalStore(this._prefs, {this.dossier});

  final SharedPreferences _prefs;
  final Directory? dossier;

  static const _favoritesKey = 'favorites';
  static const _categoriesKey = 'categories';
  static const _listPrefix = 'list:';

  List<Article> loadFavorites() =>
      _articles(_decode(_prefs.getString(_favoritesKey)));

  Future<void> saveFavorites(List<Article> articles) => _prefs.setString(
    _favoritesKey,
    jsonEncode([for (final a in articles) a.toJson()]),
  );

  /// Liste mise en cache sous une clé libre (`home`, `cat:12`, `section:pratique`…).
  List<Article> loadList(String key) => _articles(lire('$_listPrefix$key'));

  Future<void> saveList(String key, List<Article> articles) =>
      ecrire('$_listPrefix$key', [for (final a in articles) a.toJson()]);

  List<Category> loadCategories() {
    final json = lire(_categoriesKey);
    if (json is! List) return const [];
    try {
      return json.cast<Map<String, dynamic>>().map(Category.fromJson).toList();
    } on TypeError {
      return const [];
    }
  }

  Future<void> saveCategories(List<Category> categories) =>
      ecrire(_categoriesKey, [for (final c in categories) c.toJson()]);

  /// Un document JSON gardé sur le téléphone, ou null s'il n'existe pas.
  Object? lire(String cle) {
    final fichier = _fichier(cle);
    if (fichier == null) return _decode(_prefs.getString(cle));
    try {
      if (fichier.existsSync()) return _decode(fichier.readAsStringSync());
    } on FileSystemException {
      return null;
    }
    // Version 1.0 de l'app : tout était dans les préférences.
    return _decode(_prefs.getString(cle));
  }

  Future<void> ecrire(String cle, Object? json) async {
    final texte = jsonEncode(json);
    final fichier = _fichier(cle);
    if (fichier == null) {
      await _prefs.setString(cle, texte);
      return;
    }
    try {
      // Écrit à côté puis renommé : une coupure ne laisse pas un fichier tronqué.
      final brouillon = File('${fichier.path}.tmp');
      brouillon.writeAsStringSync(texte, flush: true);
      brouillon.renameSync(fichier.path);
      if (_prefs.containsKey(cle)) await _prefs.remove(cle);
    } on FileSystemException {
      // Plus de place : l'app continue avec ce qu'elle a en mémoire.
    }
  }

  File? _fichier(String cle) {
    final d = dossier;
    if (d == null) return null;
    final nom = cle.replaceAll(RegExp('[^a-zA-Z0-9_-]'), '_');
    return File('${d.path}/$nom.json');
  }

  Object? _decode(String? texte) {
    if (texte == null) return null;
    try {
      return jsonDecode(texte);
    } on FormatException {
      return null;
    }
  }

  List<Article> _articles(Object? json) {
    if (json is! List) return const [];
    try {
      return json.cast<Map<String, dynamic>>().map(Article.fromJson).toList();
    } on FormatException {
      return const [];
    } on TypeError {
      return const [];
    }
  }
}
