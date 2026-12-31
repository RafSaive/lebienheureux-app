import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../models/article.dart';
import '../services/local_store.dart';
import '../services/pause.dart';
import 'a_faire_controller.dart';
import 'dossiers_controller.dart';
import 'feed_controller.dart';
import 'horloge.dart';
import 'memoire.dart';
import 'reglages.dart';

/// La pause affichée à l'ouverture de l'app. Elle ne bouge plus une fois
/// entamée : une édition imprimée ne change pas pendant qu'on la lit.
class PauseController extends ChangeNotifier {
  PauseController({
    required this._feed,
    required this._memoire,
    required this._aFaire,
    required this._dossiers,
    required this._horloge,
    required this._reglages,
    required this._store,
  }) {
    final json = _store.lire(_cle);
    if (json is Map) {
      _minutes = json['minutes'] as int? ?? 5;
      _edition = json['edition'] as String? ?? '';
      _ids = (json['ids'] as List? ?? const []).cast<int>();
    }
    _confort = _reglages.grandConfort;
    _feed.addListener(_actualiser);
    _horloge.addListener(_actualiser);
    _memoire.addListener(notifyListeners);
    _aFaire.addListener(_actualiser);
    _dossiers.addListener(_actualiser);
    _reglages.addListener(_surReglages);
    _actualiser();
  }

  final FeedController _feed;
  final Memoire _memoire;
  final AFaireController _aFaire;
  final DossiersController _dossiers;
  final Horloge _horloge;
  final Reglages _reglages;
  final LocalStore _store;

  static const _cle = 'pause';

  int _minutes = 5;
  String _edition = '';
  List<int> _ids = const [];
  Pause? _pause;
  bool _confort = false;

  int get minutes => _minutes;
  Pause? get pause => _pause;

  bool ouvert(Article a) => _memoire.ouverts.contains(a.id);

  /// Tous les articles de la pause ont été ouverts, ou écoutés jusqu'au bout :
  /// c'est fini.
  bool get finie =>
      _pause != null &&
      _pause!.articles.isNotEmpty &&
      _pause!.articles.every(ouvert);

  /// Plus rien de neuf à lire : le journal du jour est épuisé.
  bool get toutLu => _pause != null && _pause!.articles.isEmpty;

  /// Ce qui est paru depuis ce matin et n'a pas été ouvert.
  int get restants {
    final jour = _horloge.maintenant;
    final ouverts = _memoire.ouverts;
    final pause = {for (final a in _pause?.articles ?? const <Article>[]) a.id};
    return _feed.articles.where((a) {
      final d = a.date.toLocal();
      return d.year == jour.year &&
          d.month == jour.month &&
          d.day == jour.day &&
          !ouverts.contains(a.id) &&
          !pause.contains(a.id);
    }).length;
  }

  void choisir(int minutes) {
    _minutes = minutes;
    _composer();
    notifyListeners();
  }

  /// « Encore une pause » : la suite, sans ce qui a été ouvert.
  void encore() {
    _composer();
    notifyListeners();
  }

  /// Une pause vide ses droits à minuit et à chaque rendez-vous du jour.
  String get _cleEdition {
    final d = _horloge.maintenant;
    return '${d.year}-${d.month}-${d.day}-${_horloge.moment.name}';
  }

  /// Le grand confort compte en temps d'écoute : la pause se recompose.
  void _surReglages() {
    if (_confort == _reglages.grandConfort) return;
    _confort = _reglages.grandConfort;
    _composer();
    notifyListeners();
  }

  void _actualiser() {
    if (_feed.articles.isEmpty) return;
    final parId = {for (final a in _feed.articles) a.id: a};
    final gardee = [for (final id in _ids) ?parId[id]];
    final entamee = gardee.any(ouvert);
    if (_edition == _cleEdition && entamee && gardee.length == _ids.length) {
      _pause = Pause(minutes: _minutes, articles: gardee, enEcoute: _confort);
    } else {
      _composer();
    }
    notifyListeners();
  }

  void _composer() {
    if (_feed.articles.isEmpty) return;
    final p = composerPause(
      minutes: _minutes,
      recents: _feed.articles,
      maintenant: _horloge.maintenant,
      ouverts: _memoire.ouverts,
      concerne: (a) => _aFaire.concerne(a) || _dossiers.estSuivi(a),
      enEcoute: _confort,
    );
    _pause = p;
    _ids = [for (final a in p.articles) a.id];
    _edition = _cleEdition;
    _store.ecrire(_cle, {
      'minutes': _minutes,
      'edition': _edition,
      'ids': _ids,
    });
  }

  @override
  void dispose() {
    _feed.removeListener(_actualiser);
    _horloge.removeListener(_actualiser);
    _memoire.removeListener(notifyListeners);
    _aFaire.removeListener(_actualiser);
    _dossiers.removeListener(_actualiser);
    _reglages.removeListener(_surReglages);
    super.dispose();
  }
}
