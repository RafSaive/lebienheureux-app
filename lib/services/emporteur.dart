import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import '../models/article.dart';
import '../state/reglages.dart';
import 'local_store.dart';

/// Le journal à emporter : les textes arrivent déjà avec la une, il reste à
/// ranger les images sur le téléphone pour que tout s'ouvre dans le train.
class Emporteur extends ChangeNotifier {
  Emporteur(
    this._store,
    this._reglages, {
    Future<bool> Function()? enWifi,
    Future<void> Function(String url)? telecharger,
  }) : _enWifi = enWifi ?? _wifi,
       _telecharger = telecharger ?? _versLeCache {
    final json = _store.lire(_cle);
    if (json is Map) {
      _date = DateTime.tryParse('${json['date']}');
      _articles = json['articles'] as int? ?? 0;
    }
  }

  final LocalStore _store;
  final Reglages _reglages;
  final Future<bool> Function() _enWifi;
  final Future<void> Function(String url) _telecharger;

  static const _cle = 'emporte';

  DateTime? _date;
  int _articles = 0;
  bool _enCours = false;

  /// Quand le dernier journal a été rangé dans le téléphone.
  DateTime? get date => _date;
  int get articles => _articles;
  bool get enCours => _enCours;

  Future<void> emporter(List<Article> edition) async {
    if (_enCours || edition.isEmpty) return;
    switch (_reglages.emporter) {
      case Emporter.jamais:
        return;
      case Emporter.wifi:
        if (!await _enWifi()) return;
      case Emporter.toujours:
    }
    _enCours = true;
    notifyListeners();
    var complets = 0;
    for (final a in edition) {
      var entier = true;
      for (final url in imagesDe(a)) {
        try {
          await _telecharger(url);
        } on Object catch (e) {
          entier = false;
          debugPrint('Image non emportée ($url) : $e');
        }
      }
      if (entier) complets++;
    }
    _enCours = false;
    if (complets > 0) {
      _date = DateTime.now();
      _articles = complets;
      await _store.ecrire(_cle, {
        'date': _date!.toIso8601String(),
        'articles': _articles,
      });
    }
    notifyListeners();
  }

  /// Toutes les images d'un article : la une, la vignette et celles du texte.
  static Set<String> imagesDe(Article a) => {
    ?a.imageUrl,
    ?a.thumbUrl,
    for (final m in _img.allMatches(a.contentHtml))
      if (m.group(1)!.startsWith('https://')) m.group(1)!,
  };

  static final _img = RegExp(r'''<img[^>]*?\ssrc=["']([^"']+)["']''');

  static Future<bool> _wifi() async {
    try {
      final reseaux = await Connectivity().checkConnectivity();
      return reseaux.contains(ConnectivityResult.wifi) ||
          reseaux.contains(ConnectivityResult.ethernet);
    } on Object {
      return false;
    }
  }

  static Future<void> _versLeCache(String url) async {
    final cache = DefaultCacheManager();
    if (await cache.getFileFromCache(url) != null) return;
    await cache.downloadFile(url);
  }
}
