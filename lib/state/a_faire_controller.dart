import 'dart:convert';

import 'package:flutter/foundation.dart' show ChangeNotifier, debugPrint;
import 'package:flutter/services.dart';

import '../config.dart';
import '../models/appareils.dart';
import '../models/article.dart';
import '../models/echeance.dart';
import '../services/local_store.dart';
import '../services/wp_api.dart';
import 'reglages.dart';

/// Un article qui touche un appareil coché par le lecteur.
class Concerne {
  const Concerne(this.article, this.appareils);

  final Article article;
  final List<Appareil> appareils;
}

/// L'onglet « À faire » : ce qui concerne les appareils du lecteur et les
/// échéances annoncées par les articles. Le tri se fait sur le téléphone, à
/// partir de l'index des deux derniers mois ; la liste des appareils n'est
/// jamais envoyée au site.
class AFaireController extends ChangeNotifier {
  AFaireController(
    this._api,
    this._store,
    this._reglages, {
    AssetBundle? bundle,
    DateTime Function()? maintenant,
  }) : _bundle = bundle ?? rootBundle,
       _maintenant = maintenant ?? DateTime.now {
    _index = _store.loadList(_cleIndex);
    final json = _store.lire(_cle);
    if (json is Map) {
      _faits.addAll((json['faits'] as List? ?? const []).cast<String>());
      _rappels.addAll((json['rappels'] as List? ?? const []).cast<String>());
      _indexLe = DateTime.tryParse('${json['indexLe']}');
      _completLe = DateTime.tryParse('${json['completLe']}');
      _couvert = DateTime.tryParse('${json['couvert']}');
    }
    _reglages.addListener(notifyListeners);
  }

  final WpApi _api;
  final LocalStore _store;
  final Reglages _reglages;
  final AssetBundle _bundle;
  final DateTime Function() _maintenant;

  static const _cle = 'a_faire';
  static const _cleIndex = 'index';
  static const _fraicheur = Duration(minutes: 30);

  /// On regarde deux mois en arrière : une vieille faille a déjà eu son temps.
  static const _portee = Duration(days: 60);

  /// L'index se relit en entier une fois par jour ; entre-temps, on n'en
  /// rattrape que le début.
  static const _relecture = Duration(days: 1);

  /// Cent titres par page : de quoi couvrir deux mois, même bavards.
  static const _pagesMax = 20;

  List<Article> _index = const [];
  List<Echeance> _echeances = const [];
  final _faits = <String>{};
  final _rappels = <String>{};
  DateTime? _indexLe;
  DateTime? _completLe;

  /// Jusqu'où l'index remonte sans trou ; null s'il n'est jamais arrivé.
  DateTime? _couvert;
  bool _charge = false;

  bool get charge => _charge;

  /// Au moins une partie de l'index est arrivée.
  bool get aUnIndex => _couvert != null;

  /// L'index s'arrête avant les deux mois : le jour jusqu'où il remonte.
  DateTime? get incompletDepuis {
    final c = _couvert;
    final limite = _maintenant().subtract(_portee);
    return c != null && c.difference(limite) > _relecture * 2 ? c : null;
  }

  static String cleArticle(int id) => 'a:$id';
  static String cleEcheance(Echeance e) => 'e:${e.id}';

  bool estFait(String cle) => _faits.contains(cle);
  bool aRappel(Echeance e) => _rappels.contains(cleEcheance(e));

  /// Les articles qui touchent les appareils cochés, à faire d'abord.
  List<Concerne> get concernes {
    final choix = _reglages.appareils;
    if (choix.isEmpty) return const [];
    final limite = _maintenant().subtract(_portee);
    final trouves = [
      for (final a in _index)
        if (a.date.isAfter(limite) && demandeUnGeste(a))
          if (appareilsConcernes(a, choix) case final ap when ap.isNotEmpty)
            Concerne(a, ap),
    ];
    bool fait(Concerne c) => estFait(cleArticle(c.article.id));
    return [...trouves.where((c) => !fait(c)), ...trouves.where(fait).take(5)];
  }

  bool concerne(Article a) =>
      demandeUnGeste(a) &&
      appareilsConcernes(a, _reglages.appareils).isNotEmpty;

  /// Les échéances à venir par date ; celles qui sont faites restent, barrées,
  /// jusqu'à leur terme.
  List<Echeance> get echeances {
    final maintenant = _maintenant();
    final vives = [
      for (final e in _echeances)
        if (!e.passee(maintenant)) e,
    ]..sort((a, b) => a.date.compareTo(b.date));
    bool fait(Echeance e) => estFait(cleEcheance(e));
    return [...vives.where((e) => !fait(e)), ...vives.where(fait)];
  }

  Echeance? get prochaine =>
      echeances.where((e) => !estFait(cleEcheance(e))).firstOrNull;

  /// Les échéances dont le lecteur a demandé le rappel.
  List<Echeance> get aRappeler => [
    for (final e in echeances)
      if (aRappel(e) && !estFait(cleEcheance(e))) e,
  ];

  void basculerFait(String cle) {
    if (!_faits.remove(cle)) _faits.add(cle);
    _sauver();
    notifyListeners();
  }

  void basculerRappel(Echeance e) {
    final cle = cleEcheance(e);
    if (!_rappels.remove(cle)) _rappels.add(cle);
    _sauver();
    notifyListeners();
  }

  /// Les échéances embarquées s'affichent tout de suite, sans réseau.
  Future<void> init() async {
    try {
      final texte = await _bundle.loadString('assets/donnees/echeances.json');
      final embarquees = [
        for (final j in jsonDecode(texte) as List)
          ?Echeance.fromJson((j as Map).cast<String, dynamic>()),
      ];
      final page = _store.lire('echeances_page');
      _echeances = _fusion(
        embarquees,
        page is String ? Echeance.lirePage(page) : const [],
      );
      notifyListeners();
    } on Object catch (e) {
      debugPrint('Échéances illisibles : $e');
    }
    await rafraichir();
  }

  /// Relit l'index des derniers articles et la page des échéances du site,
  /// au plus deux fois par heure.
  Future<void> rafraichir({
    bool force = false,
    Map<int, String> rubriques = const {},
  }) async {
    final avant = _indexLe;
    final maintenant = _maintenant();
    if (!force &&
        avant != null &&
        _completLe != null &&
        maintenant.difference(avant) < _fraicheur) {
      _charge = true;
      return;
    }
    await _relireIndex(maintenant, rubriques);
    try {
      final page = await _api.fetchPage(AppConfig.pageEcheances);
      final lues = Echeance.lirePage(page.contentHtml);
      if (lues.isNotEmpty) {
        await _store.ecrire('echeances_page', page.contentHtml);
        _echeances = _fusion(_echeances, lues);
      }
    } on ApiException {
      // La rédaction ne tient pas (encore) cette page : les échéances
      // embarquées suffisent.
    }
    _charge = true;
    notifyListeners();
  }

  /// Remonte l'index page par page jusqu'à deux mois en arrière. Coupé en
  /// route, il garde ce qui est arrivé, et l'écran dit jusqu'où.
  Future<void> _relireIndex(
    DateTime maintenant,
    Map<int, String> rubriques,
  ) async {
    final limite = maintenant.subtract(_portee);
    final completLe = _completLe;
    final aJour =
        completLe != null && maintenant.difference(completLe) < _relecture;
    final recus = <int, Article>{};
    DateTime? bord;
    var fini = false;

    /// Ce qui vient d'arriver touche l'index gardé : pas de trou entre les deux.
    bool raccord() =>
        _couvert != null &&
        _indexLe != null &&
        bord != null &&
        bord.isBefore(_indexLe!);

    try {
      for (var page = 1; !fini && page <= _pagesMax; page++) {
        final p = await _api.fetchIndex(
          page: page,
          du: limite,
          rubriques: rubriques,
        );
        for (final a in p.items) {
          recus[a.id] = a;
          bord = a.date;
        }
        fini = page >= p.totalPages;
        if (aJour && raccord()) break;
      }
    } on ApiException {
      // Hors-ligne : l'index gardé sur le téléphone reste valable.
    }
    final dernier = bord;
    if (dernier == null) return;

    final suite = raccord();
    _index = [
      for (final a in recus.values)
        if (demandeUnGeste(a)) a,
      if (!fini)
        for (final a in _index)
          if (!recus.containsKey(a.id) && a.date.isBefore(dernier)) a,
    ];
    _couvert = fini
        ? limite
        : suite
        ? _couvert
        : dernier;
    if (fini) _completLe = maintenant;
    _indexLe = maintenant;
    await _store.saveList(_cleIndex, _index);
    _sauver();
  }

  /// La page du site complète les échéances embarquées, et les corrige quand
  /// elle parle du même article.
  static List<Echeance> _fusion(List<Echeance> base, List<Echeance> page) {
    if (page.isEmpty) return base;
    final liens = {for (final e in page) e.lien};
    return [
      for (final e in base)
        if (e.lien.isEmpty || !liens.contains(e.lien)) e,
      ...page,
    ];
  }

  Future<void> _sauver() => _store.ecrire(_cle, {
    'faits': _faits.toList(),
    'rappels': _rappels.toList(),
    'indexLe': _indexLe?.toIso8601String(),
    'completLe': _completLe?.toIso8601String(),
    'couvert': _couvert?.toIso8601String(),
  });

  @override
  void dispose() {
    _reglages.removeListener(notifyListeners);
    super.dispose();
  }
}
