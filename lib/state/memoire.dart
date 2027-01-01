import 'package:flutter/foundation.dart';

import '../models/article.dart';
import '../services/local_store.dart';
import '../services/wp_api.dart';
import '../util/dates.dart';
import '../util/edits.dart';

/// Ce que l'app retient d'un article ouvert.
class Lecture {
  Lecture({
    required this.id,
    required this.titre,
    required this.lien,
    required this.luLe,
    required this.modifie,
    this.mark = '',
    this.edits = const [],
    this.position = 0,
  });

  final int id;
  final String titre;
  final String mark;
  final String lien;
  final DateTime luLe;

  /// Version du site au moment de la lecture.
  final DateTime modifie;

  /// En-têtes des EDIT déjà vus.
  final List<String> edits;

  /// Où la lecture s'est arrêtée, de 0 à 1.
  final double position;

  Lecture copie({
    DateTime? luLe,
    DateTime? modifie,
    List<String>? edits,
    double? position,
  }) => Lecture(
    id: id,
    titre: titre,
    mark: mark,
    lien: lien,
    luLe: luLe ?? this.luLe,
    modifie: modifie ?? this.modifie,
    edits: edits ?? this.edits,
    position: position ?? this.position,
  );

  factory Lecture.fromJson(Map<String, dynamic> j) => Lecture(
    id: j['id'] as int,
    titre: j['titre'] as String? ?? '',
    mark: j['mark'] as String? ?? '',
    lien: j['lien'] as String? ?? '',
    luLe: DateTime.parse(j['luLe'] as String),
    modifie: DateTime.parse(j['modifie'] as String),
    edits: (j['edits'] as List? ?? const []).cast<String>(),
    position: (j['position'] as num? ?? 0).toDouble(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'titre': titre,
    'mark': mark,
    'lien': lien,
    'luLe': luLe.toUtc().toIso8601String(),
    'modifie': modifie.toUtc().toIso8601String(),
    'edits': edits,
    'position': position,
  };
}

/// « Vous l'aviez lu, il a changé » : un EDIT, ou une suite parue depuis.
class Changement {
  const Changement({required this.lecture, required this.article, this.edit});

  final Lecture lecture;

  /// L'article corrigé, ou la suite.
  final Article article;

  /// La correction la plus récente ; null quand c'est une suite.
  final Edit? edit;

  bool get estUneSuite => edit == null;
}

/// Les rangs du lecteur, comme sur le site. Ils comptent des jours de
/// lecture et ne se perdent jamais.
enum Rang {
  profane('Profane', 0),
  lecteur('Lecteur', 1),
  fidele('Fidèle', 7),
  bienheureux('Bienheureux', 30),
  saint('Saint', 100);

  const Rang(this.nom, this.jours);
  final String nom;
  final int jours;

  static Rang pour(int jours) =>
      values.lastWhere((r) => jours >= r.jours, orElse: () => profane);
}

/// La mémoire de lecture, celle des articles ouverts ou écoutés jusqu'au bout.
/// Elle reste sur le téléphone : le journal ne la voit pas, il reçoit seulement
/// des demandes d'articles, comme d'un navigateur.
class Memoire extends ChangeNotifier {
  Memoire(this._store, {DateTime Function()? maintenant})
    : _maintenant = maintenant ?? DateTime.now {
    final json = _store.lire(_cle);
    if (json is! Map) return;
    try {
      for (final j in json['lectures'] as List? ?? const []) {
        final l = Lecture.fromJson((j as Map).cast<String, dynamic>());
        _lectures[l.id] = l;
      }
      _jours.addAll((json['jours'] as List? ?? const []).cast<String>());
      _suitesVues.addAll((json['suites'] as List? ?? const []).cast<int>());
      _vuLe = DateTime.tryParse(json['vuLe'] as String? ?? '');
      _visiteAvant = DateTime.tryParse(json['visiteAvant'] as String? ?? '');
      if (_store.lire(_cleReleve) case {
        'le': final String le,
        'versions': final Map versions,
      }) {
        for (final MapEntry(:key, :value) in versions.entries) {
          _versions[int.parse('$key')] = DateTime.parse('$value');
        }
        _releveLe = DateTime.parse(le);
      }
    } on Object catch (e) {
      debugPrint('Mémoire de lecture illisible : $e');
    }
  }

  final LocalStore _store;
  final DateTime Function() _maintenant;

  static const _cle = 'memoire';
  static const _cleReleve = 'modifies';
  static const _max = 400;
  static const _portee = Duration(days: 45);
  static const _parPage = 20;
  static const _absence = Duration(minutes: 30);
  static const _fraicheur = Duration(hours: 3);

  final _lectures = <int, Lecture>{};
  final _jours = <String>{};
  final _suitesVues = <int>{};

  /// Dernier passage dans l'app, et celui d'avant (après 30 minutes d'absence).
  DateTime? _vuLe;
  DateTime? _visiteAvant;

  /// Les articles du site modifiés ces 45 derniers jours, lus ou non, et le
  /// moment où l'on en a relevé la liste.
  final _versions = <int, DateTime>{};
  DateTime? _releveLe;
  List<Changement> _changements = const [];

  Set<int> get ouverts => _lectures.keys.toSet();
  Lecture? lecture(int id) => _lectures[id];
  List<Changement> get changements => _changements;
  int get joursDeLecture => _jours.length;
  Rang get rang => Rang.pour(joursDeLecture);
  DateTime? get derniereVisite => _visiteAvant;

  /// Note l'heure de passage dans le journal ; après 30 minutes d'absence, la
  /// visite précédente sert de repère pour signaler les nouveaux articles.
  void noterVisite({bool notifier = true}) {
    final maintenant = _maintenant();
    if (_vuLe == null) {
      _vuLe = maintenant;
    } else if (maintenant.difference(_vuLe!) > _absence) {
      _visiteAvant = _vuLe;
      _vuLe = maintenant;
    } else {
      _vuLe = maintenant;
    }
    _sauver();
    if (notifier) notifyListeners();
  }

  /// Paru depuis la visite précédente.
  bool estNouveau(Article a) =>
      _visiteAvant != null && a.date.isAfter(_visiteAvant!);

  /// Paru depuis la visite précédente et pas encore ouvert.
  bool estNouveauNonLu(Article a) =>
      estNouveau(a) && !_lectures.containsKey(a.id);

  /// Publié depuis moins de trois heures et pas encore ouvert.
  bool estFrais(Article a, DateTime maintenant) =>
      !_lectures.containsKey(a.id) &&
      !maintenant.isBefore(a.date) &&
      maintenant.difference(a.date) < _fraicheur;

  /// Pastille à poser devant la rubrique, ou null.
  String? pastille(Article a, DateTime maintenant) {
    if (estFrais(a, maintenant)) {
      return 'NOUVEAU · ${heure(a.date).toUpperCase()}';
    }
    if (estNouveauNonLu(a)) return 'NOUVEAU';
    return null;
  }

  /// L'article vient d'être ouvert, ou écouté jusqu'au bout.
  void ouvrir(Article a) {
    final avant = _lectures[a.id];
    final maintenant = _maintenant();
    _lectures[a.id] = Lecture(
      id: a.id,
      titre: a.title,
      mark: a.mark,
      lien: a.link,
      luLe: maintenant,
      modifie: a.modified,
      edits: {
        ...?avant?.edits,
        for (final e in lireEdits(a.contentHtml)) e.entete,
      }.toList(),
      position: avant?.position ?? 0,
    );
    if (a.estUneSuite) _suitesVues.add(a.id);
    _jours.add(maintenant.toIso8601String().substring(0, 10));
    _changements = [
      for (final c in _changements)
        if (c.article.id != a.id) c,
    ];
    _elaguer();
    _sauver();
    notifyListeners();
  }

  /// Retient l'endroit où la lecture s'arrête. Sans prévenir les écrans :
  /// rien ne change à l'affichage.
  void arreterA(int id, double position) {
    final l = _lectures[id];
    if (l == null || (l.position - position).abs() < 0.01) return;
    _lectures[id] = l.copie(position: position);
    _sauver();
  }

  /// Efface la liste des lectures. Les jours de lecture, et donc le rang,
  /// restent : ils ne se perdent jamais.
  void oublier() {
    _lectures.clear();
    _suitesVues.clear();
    _vuLe = null;
    _visiteAvant = null;
    _changements = const [];
    _sauver();
    notifyListeners();
  }

  /// « C'est noté »
  void noter(Changement c) {
    final l = _lectures[c.lecture.id];
    if (l != null) {
      if (c.estUneSuite) {
        _suitesVues.add(c.article.id);
      } else {
        _lectures[l.id] = l.copie(
          modifie: c.article.modified,
          edits: [for (final e in lireEdits(c.article.contentHtml)) e.entete],
        );
      }
    }
    _changements = [
      for (final autre in _changements)
        if (!identical(autre, c)) autre,
    ];
    _sauver();
    notifyListeners();
  }

  /// Cherche ce qui a changé parmi les articles lus ces 45 derniers jours.
  /// [recents] : les derniers articles parus, où l'on cherche les suites.
  ///
  /// Le site donne à tout le monde la même liste d'articles modifiés, puis les
  /// mêmes pages de [_parPage] articles : il n'apprend pas lesquels ont été lus.
  Future<void> verifier(WpApi api, List<Article> recents) async {
    final maintenant = _maintenant();
    final limite = maintenant.subtract(_portee);
    final lues = _lectures.values.where((l) => l.luLe.isAfter(limite)).toList()
      ..sort((a, b) => b.luLe.compareTo(a.luLe));
    if (lues.isEmpty) return;

    final trouves = <Changement>[];
    try {
      // La veille du dernier relevé : l'heure du téléphone n'est pas celle du
      // site.
      final depuis = _releveLe?.subtract(const Duration(days: 1));
      final modifies = await api.fetchModifies(
        depuis == null || depuis.isBefore(limite) ? limite : depuis,
      );
      _versions
        ..addAll(modifies)
        ..removeWhere((_, date) => date.isBefore(limite));
      _releveLe = maintenant;
      await _store.ecrire(_cleReleve, {
        'le': maintenant.toUtc().toIso8601String(),
        'versions': {
          for (final MapEntry(:key, :value) in _versions.entries)
            '$key': value.toUtc().toIso8601String(),
        },
      });

      final pages = <int>{};
      for (final l in lues) {
        final version = _versions[l.id];
        if (version == null || !version.isAfter(l.modifie)) continue;
        final connu = _changements
            .where((c) => c.article.id == l.id && !c.estUneSuite)
            .firstOrNull;
        if (connu != null && !version.isAfter(connu.article.modified)) {
          trouves.add(connu);
          continue;
        }
        final rang = _versions.values.where((d) => d.isAfter(version)).length;
        pages.add(rang ~/ _parPage + 1);
      }
      // Une retouche générale du site attendra la prochaine vérification.
      for (final page in (pages.toList()..sort()).take(5)) {
        final recu = await api.fetchPosts(
          page: page,
          perPage: _parPage,
          parModification: true,
        );
        for (final a in recu.items) {
          final l = _lectures[a.id];
          if (l == null ||
              l.luLe.isBefore(limite) ||
              !a.modified.isAfter(l.modifie) ||
              trouves.any((c) => c.article.id == a.id)) {
            continue;
          }
          final nouveaux = lireEdits(a.contentHtml)
              .where((e) => !l.edits.contains(e.entete));
          if (nouveaux.isEmpty) {
            // Une virgule déplacée : on retient la version, sans déranger.
            _lectures[l.id] = l.copie(modifie: a.modified);
          } else {
            trouves.add(
              Changement(lecture: l, article: a, edit: nouveaux.first),
            );
          }
        }
      }
    } on ApiException {
      // Hors-ligne : on garde ce qu'on savait déjà.
      return;
    }

    for (final a in recents) {
      if (!a.estUneSuite ||
          _lectures.containsKey(a.id) ||
          _suitesVues.contains(a.id)) {
        continue;
      }
      for (final l in lues) {
        if (l.lien.isEmpty || !a.date.isAfter(l.luLe)) continue;
        if (a.contentHtml.contains(l.lien)) {
          trouves.add(Changement(lecture: l, article: a));
          break;
        }
      }
    }

    trouves.sort((a, b) => b.article.modified.compareTo(a.article.modified));
    _changements = trouves;
    _sauver();
    notifyListeners();
  }

  void _elaguer() {
    if (_lectures.length <= _max) return;
    final anciennes = _lectures.values.toList()
      ..sort((a, b) => a.luLe.compareTo(b.luLe));
    for (final l in anciennes.take(_lectures.length - _max)) {
      _lectures.remove(l.id);
    }
  }

  Future<void> _sauver() => _store.ecrire(_cle, {
    'lectures': [for (final l in _lectures.values) l.toJson()],
    'jours': _jours.toList(),
    'suites': _suitesVues.toList(),
    'vuLe': ?_vuLe?.toUtc().toIso8601String(),
    'visiteAvant': ?_visiteAvant?.toUtc().toIso8601String(),
  });
}
