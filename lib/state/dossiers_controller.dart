import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../models/article.dart';
import '../models/category.dart';
import '../models/etat_des_lieux.dart';
import '../services/local_store.dart';
import 'journal_controller.dart';
import 'reglages.dart';

/// Un dossier du journal : une sous-rubrique de « Dossiers », son état des
/// lieux et ce que le lecteur en a déjà vu.
class Dossier {
  Dossier({
    required this.categorie,
    required this.suivi,
    required this.dejaVus,
    required this.articlesVus,
  }) : etat = EtatDesLieux.lire(categorie.description);

  final Category categorie;
  final EtatDesLieux etat;
  final bool suivi;

  /// Faits et questions affichés à la dernière visite, null si jamais ouvert.
  final Set<String>? dejaVus;
  final int articlesVus;

  int get id => categorie.id;
  String get nom => categorie.name;

  bool estNouveau(String ligne) => dejaVus != null && !dejaVus!.contains(ligne);

  /// Ce qui a changé depuis la dernière visite.
  int get nouveautes =>
      dejaVus == null ? 0 : etat.faits.where(estNouveau).length;

  int get nouveauxEpisodes => dejaVus == null
      ? 0
      : (categorie.count - articlesVus).clamp(0, categorie.count);
}

class DossiersController extends ChangeNotifier {
  DossiersController(this._journal, this._store, this._reglages) {
    final json = _store.lire(_cle);
    if (json is Map) {
      for (final MapEntry(:key, :value) in json.entries) {
        final id = int.tryParse('$key');
        if (id == null || value is! Map) continue;
        _vus[id] = (
          lignes: (value['lignes'] as List? ?? const []).cast<String>().toSet(),
          articles: value['articles'] as int? ?? 0,
        );
      }
    }
    _journal.addListener(notifyListeners);
    _reglages.addListener(notifyListeners);
  }

  final JournalController _journal;
  final LocalStore _store;
  final Reglages _reglages;

  static const _cle = 'dossiers_vus';
  static const slugRacine = 'dossiers';

  final _vus = <int, ({Set<String> lignes, int articles})>{};

  /// Les dossiers suivis d'abord, puis les autres.
  List<Dossier> get dossiers {
    final racine = _journal.bySlug(slugRacine);
    if (racine == null) return const [];
    final tous = [
      for (final c in _journal.categories)
        if (c.parent == racine.id && c.count > 0) _dossier(c),
    ];
    return [...tous.where((d) => d.suivi), ...tous.where((d) => !d.suivi)];
  }

  /// Celui que montre le widget.
  Dossier? get premierSuivi => dossiers.where((d) => d.suivi).firstOrNull;

  Dossier? parId(int id) => dossiers.where((d) => d.id == id).firstOrNull;

  /// Le dossier auquel appartient un article, s'il y en a un.
  Dossier? pour(Article a) {
    for (final d in dossiers) {
      if (a.categoryIds.contains(d.id) || a.categories.contains(d.nom)) {
        return d;
      }
    }
    return null;
  }

  bool estSuivi(Article a) => a.categoryIds.any(_reglages.dossiers.contains);

  Future<void> basculer(Dossier d) => _reglages.basculerDossier(d.id);

  /// Le lecteur referme le dossier : tout ce qui y est écrit est vu.
  void marquerVu(Dossier d) {
    _vus[d.id] = (
      lignes: {...d.etat.faits, ...d.etat.questions},
      articles: d.categorie.count,
    );
    _store.ecrire(_cle, {
      for (final MapEntry(:key, :value) in _vus.entries)
        '$key': {'lignes': value.lignes.toList(), 'articles': value.articles},
    });
    notifyListeners();
  }

  Dossier _dossier(Category c) => Dossier(
    categorie: c,
    suivi: _reglages.dossiers.contains(c.id),
    dejaVus: _vus[c.id]?.lignes,
    articlesVus: _vus[c.id]?.articles ?? 0,
  );

  @override
  void dispose() {
    _journal.removeListener(notifyListeners);
    _reglages.removeListener(notifyListeners);
    super.dispose();
  }
}
