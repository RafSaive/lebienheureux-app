import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../ecoute/ecoute_controller.dart';
import '../ecoute/edition_lue.dart';
import '../ecoute/enregistrements.dart';
import '../models/article.dart';
import '../services/local_store.dart';
import '../services/wp_api.dart';
import 'feed_controller.dart';
import 'horloge.dart';

/// L'édition à écouter, celle du jour ou, tant qu'elle n'est pas prête, celle
/// de la veille. Elle se lance d'un geste, depuis l'app comme depuis la
/// voiture, et reprend au sujet où l'on s'était arrêté.
class EditionController extends ChangeNotifier {
  EditionController({
    required this._api,
    required this._feed,
    required this._ecoute,
    required this._enregistrements,
    required this._store,
    required this._horloge,
  }) {
    _feed.addListener(_surJournal);
    _ecoute.addListener(_suivre);
    charger();
  }

  final WpApi _api;
  final FeedController _feed;
  final EcouteController _ecoute;
  final Enregistrements _enregistrements;
  final LocalStore _store;
  final Horloge _horloge;

  static const _cle = 'edition-lue';

  /// Passé le lendemain midi, une édition n'est plus un journal.
  static const peremption = Duration(hours: 36);

  /// Le site n'est pas interrogé plus souvent que cela.
  static const _fraicheur = Duration(minutes: 10);

  EditionLue? _edition;
  List<Article> _articles = const [];
  Duration _duree = Duration.zero;
  DateTime? _demande;
  Future<void>? _enCharge;

  /// Le dernier sujet entendu de l'édition en cours.
  int? _dernier;

  EditionLue? get edition => _edition;
  List<Article> get articles => _articles;

  /// La durée des lectures, sans les transitions, arrondie à la minute.
  int get minutes => (_duree.inSeconds / 60).ceil();

  /// C'est elle qu'on entend en ce moment.
  bool get enCours => _edition != null && _ecoute.edition == _edition?.cle;

  /// Rang du sujet où reprendre : zéro si rien n'est entamé.
  int get reprise {
    final json = _store.lire(_cle);
    if (json is! Map || json['edition'] != _edition?.cle) return 0;
    final i = _articles.indexWhere((a) => a.id == json['article']);
    return i < 0 ? 0 : i;
  }

  /// L'édition a été écoutée jusqu'au bout.
  bool get entendue {
    final json = _store.lire(_cle);
    return json is Map &&
        json['edition'] == _edition?.cle &&
        json['fin'] == true;
  }

  Future<void> charger() => _enCharge ??= _charger().whenComplete(() {
    _enCharge = null;
  });

  Future<void> _charger() async {
    final maintenant = _horloge.maintenant;
    if (_demande case final d? when maintenant.difference(d) < _fraicheur) {
      return;
    }
    try {
      final edition = await _api.fetchEditionLue();
      _demande = maintenant;
      if (edition == null || _agee(edition, maintenant)) {
        _edition = null;
        _articles = const [];
        notifyListeners();
        return;
      }
      final ids = [for (final s in edition.sujets) s.article];
      final connus = {for (final a in _feed.articles) a.id: a};
      final manquants = [
        for (final id in ids)
          if (!connus.containsKey(id)) id,
      ];
      if (manquants.isNotEmpty) {
        final page = await _api.fetchPosts(ids: manquants, perPage: 100);
        connus.addAll({for (final a in page.items) a.id: a});
      }
      final articles = [for (final id in ids) ?connus[id]];
      final voix = await _enregistrements.pour(articles);
      _edition = edition;
      _articles = [
        for (final a in articles)
          if (voix.containsKey(a.id)) a,
      ];
      _duree = _articles.fold(
        Duration.zero,
        (d, a) =>
            d +
            (voix[a.id]!.duree ??
                Duration(seconds: (a.dureeEcoute * 60).round())),
      );
      if (_articles.isEmpty) _edition = null;
      notifyListeners();
    } on ApiException {
      // Sans réseau, l'édition déjà connue reste proposée.
    }
  }

  static bool _agee(EditionLue e, DateTime maintenant) =>
      maintenant.toLocal().difference(e.jour) > peremption;

  /// Lance l'édition, ou la reprend là où elle s'était arrêtée. Rend faux s'il
  /// n'y a rien à écouter.
  Future<bool> ecouter({bool depuisLeDebut = false}) async {
    if (enCours) {
      await _ecoute.reprendre();
      return true;
    }
    if (_edition == null) await charger();
    final edition = _edition;
    if (edition == null) return false;
    await _ecoute.ecouterEdition(
      edition,
      _articles,
      depuis: depuisLeDebut || entendue ? 0 : reprise,
    );
    return _ecoute.active;
  }

  Future<void> basculer() =>
      enCours && _ecoute.enLecture ? _ecoute.pause() : ecouter();

  void _surJournal() {
    if (!_feed.loading) charger();
  }

  void _suivre() {
    if (enCours) {
      final article = _ecoute.article?.id;
      if (article != null && article != _dernier) {
        _dernier = article;
        _store.ecrire(_cle, {'edition': _edition!.cle, 'article': article});
      }
    } else if (_dernier != null) {
      _dernier = null;
      if (_ecoute.derniereFinie == _edition?.cle) {
        _store.ecrire(_cle, {'edition': _edition!.cle, 'fin': true});
      }
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _feed.removeListener(_surJournal);
    _ecoute.removeListener(_suivre);
    super.dispose();
  }
}
