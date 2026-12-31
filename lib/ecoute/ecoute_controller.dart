import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../models/article.dart';
import '../state/reglages.dart';
import 'enregistrements.dart';
import 'lecteur.dart';
import 'moteur_vocal.dart';
import 'texte_a_dire.dart';

/// Où l'écoute rend compte de ce qu'elle fait : écran verrouillé, centre de
/// contrôle, casque (voir `ecran_verrouille.dart`).
abstract class VitrineEcoute {
  void montrer({
    required Article? article,
    required bool enLecture,
    required bool prepare,
    required int rang,
    required int total,
  });
}

enum EtatEcoute { arret, prepare, lecture, pause }

/// « Écouter l'édition » : lit une suite d'articles, téléphone en poche.
///
/// La voix du journal d'abord : un article enregistré par la rédaction se joue
/// tel quel. S'il ne l'est pas encore, l'app le dit et propose la voix du
/// téléphone : le texte est alors découpé en morceaux et, pendant que l'un se
/// joue, les suivants se fabriquent. Quitter l'écran n'arrête rien.
class EcouteController extends ChangeNotifier {
  EcouteController({
    required this._moteur,
    required this._lecteur,
    required this._reglages,
    required this._dossier,
    this._vitrine,
    this._enregistrements,
    this._texte = const TexteADire(),
    this._liaisons = false,
    this._surEcoute,
    this._surFin,
    DateTime Function()? maintenant,
  }) : _maintenant = maintenant ?? DateTime.now {
    _abonnements = [
      _lecteur.morceau.listen(_surMorceau),
      _lecteur.epuise.listen((_) => _surEpuise()),
      _lecteur.enLecture.listen(_surLecture),
      // Une panne annoncée en retard vise une écoute déjà remplacée.
      _lecteur.panne.listen((_) {
        if (_chargee == _generation) _surPanne(_interrompue);
      }),
    ];
  }

  final MoteurVocal _moteur;
  final Lecteur _lecteur;
  final Reglages _reglages;
  final Future<Directory> Function() _dossier;
  final VitrineEcoute? _vitrine;
  final Enregistrements? _enregistrements;
  final TexteADire _texte;

  /// Les phrases de liaison du journal sont dans l'app.
  final bool _liaisons;
  final DateTime Function() _maintenant;

  /// Un article commence à se faire entendre ; sans voix du journal, c'est le
  /// téléphone qui parle.
  final void Function(Article article, VoixDuJournal? voix)? _surEcoute;

  /// Un article ne se fait plus entendre : combien de temps il a parlé, et s'il
  /// est allé au bout.
  final void Function(
    Article article,
    Duration temps,
    bool terminee,
    VoixDuJournal? voix,
  )?
  _surFin;
  late final List<StreamSubscription<Object?>> _abonnements;

  static const _interrompue = 'La lecture s’est interrompue.';
  static const _sansReseau = 'Sans réseau, Julie ne peut pas lire.';

  static const vitesses = [0.8, 1.0, 1.15, 1.3, 1.5];

  /// Nombre de morceaux prêts d'avance.
  static const _avance = 3;

  /// Tout ce qu'on a demandé d'entendre ; [_file] n'en garde que le lisible.
  List<Article> _demande = const [];
  List<Article> _file = const [];
  int _rang = 0;
  EtatEcoute _etat = EtatEcoute.arret;
  String? _erreur;

  /// Ce que la voix du journal ne peut pas lire maintenant.
  ({List<Article> articles, int depuis, String message})? _proposition;

  /// Où une panne a coupé l'écoute, dans l'enregistrement s'il y en a un.
  ({List<Article> articles, int depuis, bool telephone, Duration position})?
  _coupure;
  bool _avecTelephone = false;
  int _absents = 0;

  // Une nouvelle écoute, ou un saut d'article, rend caduc le travail en cours.
  int _generation = 0;

  /// L'écoute dont le lecteur tient le premier morceau, et celle dont on traite
  /// déjà la panne : elle peut s'annoncer deux fois.
  int? _chargee;
  int? _enPanne;
  List<_Morceau> _morceaux = const [];
  Map<int, Enregistrement> _voix = const {};
  int _fabriques = 0;
  int _enCours = 0;

  /// L'article qu'on entend, déjà annoncé, et depuis combien de temps.
  ({Article article, VoixDuJournal? voix})? _entendu;
  Duration _parle = Duration.zero;
  DateTime? _parleDepuis;
  bool _affame = false;
  bool _fabrique = false;

  Timer? _minuterie;
  DateTime? _arretPrevu;
  bool _finArticle = false;

  List<Article> get file => _file;
  int get rang => _rang;
  Article? get article => _rang < _file.length ? _file[_rang] : null;
  EtatEcoute get etat => _etat;
  bool get active => _etat != EtatEcoute.arret;
  bool get enLecture => _etat == EtatEcoute.lecture;
  bool get prepare => _etat == EtatEcoute.prepare;
  String? get erreur => _erreur;

  /// Pourquoi la voix du journal se tait ; la voix du téléphone attend un oui.
  String? get proposition => _proposition?.message;

  /// Une panne a coupé l'écoute : [reessayer] la reprend au même endroit.
  bool get peutReessayer => _coupure != null;

  /// Articles de la pause laissés de côté, faute d'enregistrement.
  int get absents => _absents;
  MoteurVocal get moteur => _moteur;
  double get vitesse => _reglages.vitesse;

  /// Heure de l'arrêt programmé.
  DateTime? get arretPrevu => _arretPrevu;
  bool get arretFinArticle => _finArticle;

  bool lit(int articleId) => active && article?.id == articleId;

  /// La voix du journal lit l'article en cours ; sinon, c'est le téléphone.
  bool get voixDuJournal => voix != null;

  /// Celle qui a enregistré l'article en cours.
  VoixDuJournal? get voix => _voix[article?.id]?.voix;

  /// Bouton d'un article : lance, met en pause ou reprend.
  Future<void> basculer(Article a) {
    if (!lit(a.id)) return ecouter([a]);
    return enLecture ? pause() : reprendre();
  }

  /// Lit [articles] à partir de [depuis]. Avec [choisi], c'est cet article-là
  /// qu'on veut entendre, pas le suivant s'il manque.
  Future<void> ecouter(
    List<Article> articles, {
    int depuis = 0,
    bool choisi = false,
    bool telephone = false,
  }) => _lire(articles, depuis: depuis, choisi: choisi, telephone: telephone);

  /// Reprend après une panne, là où la voix s'était tue.
  Future<void> reessayer() async {
    final c = _coupure;
    if (c == null) return;
    await _lire(
      c.articles,
      depuis: c.depuis,
      choisi: true,
      telephone: c.telephone,
      reprise: c.position,
    );
  }

  Future<void> _lire(
    List<Article> articles, {
    required int depuis,
    bool choisi = false,
    bool telephone = false,
    Duration? reprise,
  }) async {
    if (articles.isEmpty) return;
    final generation = ++_generation;
    _demande = _file = List.of(articles);
    _rang = depuis;
    _erreur = null;
    _proposition = null;
    _coupure = null;
    _absents = 0;
    _avecTelephone = telephone || _reglages.voixSecours;
    _changer(EtatEcoute.prepare);
    await _moteur.arreter();
    await _lecteur.arreter();

    final voix = await _enregistrements?.pour(articles) ?? const {};
    if (generation != _generation) return;
    _voix = voix;
    // La voix du téléphone ne sert que s'il manque un enregistrement. Sans
    // elle, on lit ceux qui existent.
    var relais = _avecTelephone;
    if (relais && !_toutEnregistre) {
      relais = await _moteur.preparer();
      if (generation != _generation) return;
    }
    if (!relais) {
      final suite = articles.skip(depuis);
      final premier = choisi
          ? suite.take(1).where((a) => voix.containsKey(a.id)).firstOrNull
          : suite.where((a) => voix.containsKey(a.id)).firstOrNull;
      if (premier == null) {
        final injoignable = _enregistrements?.injoignable ?? false;
        if (injoignable) _retenir(reprise ?? Duration.zero);
        if (_avecTelephone) {
          _echec(
            injoignable
                ? _sansReseau
                : 'Aucune voix française n’est installée sur cet appareil. '
                      'Vous pouvez en ajouter une dans ses réglages.',
          );
        } else {
          _proposer(
            injoignable
                ? _sansReseau
                : articles.length == 1 || choisi
                ? 'Julie n’a pas encore lu cet article.'
                : 'Julie n’a pas encore lu ces articles.',
          );
        }
        return;
      }
      _file = [
        for (final a in articles)
          if (voix.containsKey(a.id)) a,
      ];
      _absents = articles.length - _file.length;
      depuis = _rang = _file.indexOf(premier);
    }
    await _lecteur.preparer();
    await _lecteur.vitesse(_reglages.vitesse);
    await _depuisArticle(
      depuis,
      generation,
      avecAccueil: _file.length > 1 && reprise == null,
      position: reprise ?? Duration.zero,
    );
  }

  /// La voix du téléphone prend la place de Julie ; [toujours] pour ne plus
  /// poser la question.
  Future<void> avecLeTelephone({bool toujours = false}) async {
    final p = _proposition;
    if (p == null) return;
    if (toujours) await _reglages.setVoixSecours(true);
    await ecouter(p.articles, depuis: p.depuis, telephone: true);
  }

  void _proposer(String message) {
    _generation++;
    _proposition = (articles: _demande, depuis: _depuis, message: message);
    _changer(EtatEcoute.arret);
  }

  /// La place de l'article en cours dans ce qu'on a demandé.
  int get _depuis {
    final a = article;
    return a == null ? 0 : math.max(0, _demande.indexOf(a));
  }

  void _retenir(Duration position) => _coupure = (
    articles: _demande,
    depuis: _depuis,
    telephone: _avecTelephone,
    position: position,
  );

  /// Où l'on en est dans l'enregistrement de l'article ; zéro avec la voix du
  /// téléphone, ou pendant une phrase de liaison.
  Duration get _position {
    final m = _enCours < _morceaux.length ? _morceaux[_enCours] : null;
    return m != null && m.contenu == _voix[article?.id]?.url
        ? _lecteur.position
        : Duration.zero;
  }

  bool get _toutEnregistre => _file.every((a) => _voix.containsKey(a.id));

  Future<void> _depuisArticle(
    int depuis,
    int generation, {
    bool avecAccueil = false,
    Duration position = Duration.zero,
  }) async {
    _rang = depuis;
    final maintenant = _maintenant();
    // Entre deux enregistrements, les phrases de liaison viennent du journal,
    // ou se taisent : demander un son absent ferait tomber toute l'écoute.
    final duJournal = _toutEnregistre;
    final phrases = _file.length > 1 && (_liaisons || !duJournal);
    _morceaux = [
      if (avecAccueil && phrases)
        duJournal
            ? _Morceau.joue(depuis, TexteADire.liaisonAccueil(maintenant))
            : _Morceau(depuis, TexteADire.accueil(_file.length, maintenant)),
      for (var i = depuis; i < _file.length; i++)
        if (_voix[_file[i].id] case final e?)
          _Morceau.joue(i, e.url)
        else
          for (final t in _texte.morceaux(_file[i])) _Morceau(i, t),
      if (phrases)
        duJournal
            ? _Morceau.joue(_file.length - 1, TexteADire.liaisonFin)
            : _Morceau(_file.length - 1, TexteADire.fin),
    ];
    _fabriques = 0;
    _enCours = 0;
    _affame = true;
    _fabrique = false;
    _changer(EtatEcoute.prepare);
    await _fabriquer(
      generation,
      position: _morceaux.first.enregistre ? position : Duration.zero,
    );
  }

  /// Garde toujours quelques morceaux d'avance sur la lecture.
  Future<void> _fabriquer(
    int generation, {
    Duration position = Duration.zero,
  }) async {
    if (_fabrique) return;
    _fabrique = true;
    try {
      final dossier = (await _dossier()).path;
      while (generation == _generation &&
          _fabriques < _morceaux.length &&
          _fabriques < _enCours + _avance) {
        final i = _fabriques;
        final m = _morceaux[i];
        final chemin = m.enregistre
            ? m.contenu
            : await _moteur.dire(
                m.contenu,
                dossier: dossier,
                nom: 'ecoute-$generation-$i',
              );
        if (generation != _generation) return;
        if (i == 0) {
          await _lecteur.charger(chemin);
          _chargee = generation;
          if (position > Duration.zero) await _lecteur.allerA(0, position);
        } else {
          await _lecteur.ajouter(chemin);
        }
        if (generation != _generation) return;
        _fabriques++;
        if (_affame) {
          _affame = false;
          if (i > 0) await _lecteur.allerA(i);
          if (_etat != EtatEcoute.pause) {
            await _lecteur.jouer();
            _changer(EtatEcoute.lecture);
          }
        }
      }
    } on Object catch (e) {
      debugPrint('Écoute interrompue : $e');
      if (generation == _generation) {
        await _surPanne(e is VoixIndisponible ? e.message : _interrompue);
      }
    } finally {
      if (generation == _generation) _fabrique = false;
    }
  }

  void _surMorceau(int index) {
    if (!active || _morceaux.isEmpty) return;
    final i = index.clamp(0, _morceaux.length - 1);
    if (i < _enCours) return;
    _enCours = i;
    final rang = _morceaux[i].article;
    if (rang != _rang) {
      _finir(terminee: true);
      if (_finArticle) {
        _finArticle = false;
        _rang = rang;
        pause();
        return;
      }
      _rang = rang;
      notifyListeners();
      _afficher();
      _annoncer();
    }
    _fabriquer(_generation);
  }

  void _surEpuise() {
    if (!active) return;
    if (_fabriques >= _morceaux.length) {
      _finir(terminee: true);
      arreter();
    } else {
      // La voix va plus vite que le téléphone : on reprend dès que possible.
      _enCours = _fabriques;
      _affame = true;
      _changer(EtatEcoute.prepare);
      _fabriquer(_generation);
    }
  }

  /// Un enregistrement ne se charge pas, le plus souvent faute de réseau : la
  /// voix du téléphone peut reprendre l'article, qui est déjà dans l'app. Si
  /// elle manque ou tombe à son tour, on s'arrête pour [message], en gardant la
  /// place.
  Future<void> _surPanne(String message) async {
    if (!active || _enPanne == _generation) return;
    final generation = _enPanne = _generation;
    _retenir(_position);
    if (_voix.isNotEmpty) {
      final nom = (voix ?? VoixDuJournal.julie).nom;
      message = 'Le réseau a lâché, $nom s’est arrêtée.';
      _voix = const {};
      if (!_avecTelephone) {
        _proposer(message);
        await _lecteur.arreter();
        return;
      }
      final relais = await _moteur.preparer();
      if (generation != _generation) return;
      if (relais) {
        _coupure = null;
        await _sauter(_rang);
        return;
      }
    }
    _echec(message);
    await _moteur.arreter();
    await _lecteur.arreter();
  }

  void _surLecture(bool joue) {
    // Appel entrant, casque débranché : le système a coupé le son lui-même.
    if (!joue && _etat == EtatEcoute.lecture && !_affame) {
      _changer(EtatEcoute.pause);
    } else if (joue && _etat == EtatEcoute.pause) {
      _changer(EtatEcoute.lecture);
    }
  }

  Future<void> pause() async {
    if (_etat != EtatEcoute.lecture && _etat != EtatEcoute.prepare) return;
    _changer(EtatEcoute.pause);
    await _lecteur.pause();
  }

  Future<void> reprendre() async {
    if (_etat != EtatEcoute.pause) return;
    if (_affame) {
      _changer(EtatEcoute.prepare);
      await _fabriquer(_generation);
      return;
    }
    _changer(EtatEcoute.lecture);
    await _lecteur.jouer();
  }

  Future<void> suivant() => _sauter(_rang + 1);
  Future<void> precedent() => _sauter(_rang - 1);

  Future<void> _sauter(int rang) async {
    if (!active) return;
    if (rang >= _file.length) return arreter();
    if (rang != _rang) _finir(terminee: false);
    final generation = ++_generation;
    await _moteur.arreter();
    await _lecteur.arreter();
    await _depuisArticle(rang < 0 ? 0 : rang, generation);
  }

  Future<void> arreter() async {
    if (!active) return;
    _generation++;
    _morceaux = const [];
    _minuterie?.cancel();
    _minuterie = null;
    _arretPrevu = null;
    _finArticle = false;
    _changer(EtatEcoute.arret);
    await _moteur.arreter();
    await _lecteur.arreter();
    await _nettoyer();
  }

  Future<void> setVitesse(double v) async {
    await _reglages.setVitesse(v);
    await _lecteur.vitesse(v);
    notifyListeners();
  }

  /// Arrêt programmé : dans [duree], ou à la fin de l'article, ou jamais.
  void programmerArret({Duration? duree, bool finArticle = false}) {
    _minuterie?.cancel();
    _minuterie = null;
    _arretPrevu = null;
    _finArticle = finArticle;
    if (duree != null) {
      _arretPrevu = _maintenant().add(duree);
      _minuterie = Timer(duree, arreter);
    }
    notifyListeners();
  }

  void _echec(String message) {
    _generation++;
    _erreur = message;
    _changer(EtatEcoute.arret);
  }

  void effacerErreur() {
    _erreur = null;
    _proposition = null;
    _coupure = null;
    notifyListeners();
  }

  void _changer(EtatEcoute e) {
    _mesurer();
    _etat = e;
    if (e == EtatEcoute.lecture) _parleDepuis = _maintenant();
    notifyListeners();
    _afficher();
    if (e == EtatEcoute.lecture) _annoncer();
    if (e == EtatEcoute.arret) _finir(terminee: false);
  }

  /// Seul le temps où la voix parle compte, pas les silences.
  void _mesurer() {
    if (_parleDepuis case final d?) _parle += _maintenant().difference(d);
    _parleDepuis = null;
  }

  void _finir({required bool terminee}) {
    final e = _entendu;
    if (e == null) return;
    _mesurer();
    _surFin?.call(e.article, _parle, terminee, e.voix);
    _entendu = null;
    _parle = Duration.zero;
    if (enLecture) _parleDepuis = _maintenant();
  }

  /// Une seule fois par article : ni la pause ni la reprise ne recomptent.
  void _annoncer() {
    final a = article;
    if (a == null || a.id == _entendu?.article.id) return;
    _entendu = (article: a, voix: voix);
    _surEcoute?.call(a, voix);
  }

  void _afficher() => _vitrine?.montrer(
    article: active ? article : null,
    enLecture: enLecture,
    prepare: prepare,
    rang: _rang,
    total: _file.length,
  );

  /// Les fichiers audio ne servent qu'une fois.
  Future<void> _nettoyer() async {
    try {
      final d = await _dossier();
      for (final f in d.listSync()) {
        if (f is File && f.uri.pathSegments.last.startsWith('ecoute-')) {
          f.deleteSync();
        }
      }
    } on FileSystemException {
      // Un fichier encore ouvert partira la prochaine fois.
    }
  }

  @override
  void dispose() {
    _generation++;
    _minuterie?.cancel();
    for (final a in _abonnements) {
      a.cancel();
    }
    _lecteur.dispose();
    super.dispose();
  }
}

class _Morceau {
  const _Morceau(this.article, this.contenu) : enregistre = false;
  const _Morceau.joue(this.article, this.contenu) : enregistre = true;

  /// Rang de l'article dans la file.
  final int article;

  /// Le texte à dire, ou l'adresse du fichier à jouer.
  final String contenu;
  final bool enregistre;
}
