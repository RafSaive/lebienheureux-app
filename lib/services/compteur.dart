import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

import '../config.dart';
import '../models/article.dart';
import '../state/reglages.dart';
import 'local_store.dart';

/// Le compteur du journal : combien, jamais qui.
///
/// Il ajoute des unités à l'Umami du site (ouvertures, articles, temps de
/// lecture, écoutes…), sans identifiant, sans modèle de téléphone et sans rien
/// de ce que le lecteur a coché ou écrit. C'est le téléphone qui sait s'il a déjà été
/// compté cette semaine, et il ne le dit pas. Une demande perdue est perdue :
/// rien n'est mis de côté pour plus tard.
class Compteur {
  Compteur({
    required this._reglages,
    required this._store,
    required this._client,
    this._maintenant = DateTime.now,
    TargetPlatform? systeme,
    Future<String> Function()? version,
  }) : _apple = (systeme ?? defaultTargetPlatform) == TargetPlatform.iOS,
       _version = version ?? _lireVersion;

  final Reglages _reglages;
  final LocalStore _store;

  /// Null : rien ne part (essais, versions de développement).
  final http.Client? _client;
  final DateTime Function() _maintenant;
  final bool _apple;
  final Future<String> Function() _version;

  static const _cle = 'compteur';

  /// Une absence plus longue compte pour une nouvelle ouverture.
  static const _absence = Duration(minutes: 30);

  /// Un passage plus court est un doigt qui glisse, pas une lecture.
  static const _passage = Duration(seconds: 3);

  /// Ce que le téléphone retient pour ne pas compter deux fois.
  late final Map<String, dynamic> _notes = switch (_store.lire(_cle)) {
    final Map<dynamic, dynamic> m => {...m.cast<String, dynamic>()},
    _ => {},
  };

  bool _ouvert = false;
  DateTime? _partiLe;

  /// Depuis quand le journal est sous les yeux.
  DateTime? _depuis;

  static Future<String> _lireVersion() async =>
      (await PackageInfo.fromPlatform()).version;

  /// Rien ne part avant la fin de l'accueil, où le compteur est expliqué.
  bool get _permis =>
      _client != null && _reglages.accueilFait && _reglages.compter;

  /// Le journal est sous les yeux.
  void ouvrir() {
    if (!_permis) return;
    final parti = _partiLe;
    final maintenant = _maintenant();
    _partiLe = null;
    _depuis ??= maintenant;
    if (_ouvert && (parti == null || maintenant.difference(parti) < _absence)) {
      return;
    }
    _ouvert = true;
    final debut =
        DateTime.tryParse('${_notes['debut']}') ??
        DateTime(maintenant.year, maintenant.month, maintenant.day);
    final lundi = DateTime(
      maintenant.year,
      maintenant.month,
      maintenant.day - (maintenant.weekday - 1),
    );
    final semaine = '${lundi.year}-${lundi.month}-${lundi.day}';
    final mois = '${maintenant.year}-${maintenant.month}';

    _envoyer(url: '/app', nom: 'app-ouverte', avecVersion: true);
    // Une fois par téléphone et par semaine : le nombre de lecteurs actifs,
    // sans avoir à les reconnaître.
    if (_notes['semaine'] != semaine) {
      _evenement('app-semaine', {
        'depuis': _anciennete(maintenant.difference(debut)),
        'grand confort': _reglages.grandConfort ? 'oui' : 'non',
        'notifications': _reglages.auMoinsUnAvis ? 'oui' : 'non',
      });
    }
    if (_notes['mois'] != mois) _evenement('app-mois');
    _noter({
      'debut': debut.toIso8601String(),
      'semaine': semaine,
      'mois': mois,
    });
  }

  /// L'app passe à l'arrière.
  void quitter() {
    final maintenant = _maintenant();
    _partiLe = maintenant;
    if (_depuis case final d?) {
      _evenement('temps-app', _duree(maintenant.difference(d)));
    }
    _depuis = null;
  }

  /// Par où l'on arrive, quand ce n'est pas par l'icône : `widget`,
  /// `notification`, `lien`, `partage`.
  void arrivee(String par) => _evenement('arrivee', {'par': par});

  /// Un article compte à la même adresse que sur le site : l'Umami donne le
  /// total, et l'étiquette sépare l'app du site.
  void article(Article a) =>
      _envoyer(url: Uri.parse(a.link).path, titre: a.title);

  /// L'article a été lu jusqu'au bout, en un temps crédible.
  void articleLu(Article a) => _evenement('article-lu', null, a);

  /// Le temps passé sur un article, et jusqu'où l'on est descendu (0 à 1).
  /// Rend faux si c'est trop court pour compter.
  bool tempsDeLecture(Article a, Duration temps, double profondeur) {
    if (temps < _passage) return false;
    _evenement('temps-de-lecture', {
      ..._duree(temps),
      'profondeur': '${(profondeur.clamp(0, 1) * 4).floor() * 25} %',
    }, a);
    return true;
  }

  /// Un écran de l'app : `pause`, `dossiers`, `secours`…
  void ecran(String nom) => _envoyer(url: '/app/$nom');

  /// 2, 5 ou 10 minutes, quand le lecteur change d'avis.
  void pauseChoisie(int minutes) =>
      _evenement('pause-choisie', {'minutes': minutes});

  /// « Tout le journal », ouvert depuis le `haut` ou la `fin` de la pause, ou
  /// par une `notification`.
  void toutLeJournal(String depuis) =>
      _evenement('tout-le-journal', {'depuis': depuis});

  /// Jusqu'où l'on déroule le journal, en nombre d'articles.
  void defilement(int articles) =>
      _evenement('defilement', {'articles': articles});

  /// Une recherche a servi. Les mots tapés, eux, ne vont qu'au site, qui y
  /// répond : ils ne sont pas comptés.
  void recherche({required bool trouve}) =>
      _evenement('recherche', {'trouve': trouve ? 'oui' : 'non'});

  /// Une pause lue en entier, comptée une fois.
  void pauseFinie(int minutes, Iterable<int> articles) {
    final signature = articles.join(',');
    if (!_permis || _notes['pause'] == signature) return;
    _noter({'pause': signature});
    _evenement('pause-finie', {'minutes': minutes});
  }

  /// Un article commence à se faire entendre, par une [voix] du journal ou,
  /// à défaut, par celle du téléphone.
  void ecoute(Article a, {required String? voix}) =>
      _evenement('ecoute', {'voix': voix ?? _telephone}, a);

  /// L'écoute d'un article s'arrête : combien de temps, et jusqu'au bout ?
  void finEcoute(
    Article a,
    Duration temps, {
    required bool terminee,
    required String? voix,
  }) {
    if (temps < _passage) return;
    _evenement('temps-d-ecoute', {
      ..._duree(temps),
      'terminee': terminee ? 'oui' : 'non',
      'voix': voix ?? _telephone,
    }, a);
  }

  void partage(String quoi, [Article? a]) =>
      _evenement('partage', {'quoi': quoi}, a);

  static const _telephone = 'téléphone';

  /// Le nombre exact pour les moyennes, la tranche pour lire Umami d'un coup
  /// d'œil.
  static Map<String, Object> _duree(Duration d) => {
    'secondes': d.inSeconds,
    'duree': switch (d.inSeconds) {
      < 30 => 'moins de 30 s',
      < 120 => 'de 30 s à 2 min',
      < 300 => 'de 2 à 5 min',
      < 900 => 'de 5 à 15 min',
      _ => 'plus de 15 min',
    },
  };

  static String _anciennete(Duration d) => switch (d.inDays) {
    < 7 => 'moins d’une semaine',
    < 31 => 'moins d’un mois',
    < 183 => 'moins de six mois',
    _ => 'plus de six mois',
  };

  void _noter(Map<String, Object> neuf) {
    _notes.addAll(neuf);
    _store.ecrire(_cle, _notes);
  }

  /// Un évènement sur un article porte son adresse : dans Umami, filtrer sur
  /// une page montre aussi ses lectures et ses écoutes.
  void _evenement(String nom, [Map<String, Object>? details, Article? a]) =>
      _envoyer(
        url: a == null ? '/app' : Uri.parse(a.link).path,
        titre: a?.title,
        nom: nom,
        details: details,
      );

  Future<void> _envoyer({
    required String url,
    String? titre,
    String? nom,
    Map<String, Object>? details,
    bool avecVersion = false,
  }) async {
    if (!_permis) return;
    try {
      final version = await _version();
      await _client!
          .post(
            Uri.parse(AppConfig.compteurUrl),
            headers: {
              'Content-Type': 'application/json',
              // Umami ignore ce qui ressemble à un robot. Le même texte pour
              // tous les iPhone, et le même pour tous les Android.
              'User-Agent':
                  '${_apple ? 'Mozilla/5.0 (iPhone; CPU iPhone OS like Mac OS X)' : 'Mozilla/5.0 (Android; Mobile)'} '
                  'LeBienHeureux/$version',
            },
            body: jsonEncode({
              'type': 'event',
              'payload': {
                'website': AppConfig.compteurSite,
                'hostname': AppConfig.compteurHote,
                'tag': _apple ? 'app-iphone' : 'app-android',
                'url': url,
                'title': ?titre,
                'name': ?nom,
                'data': ?(avecVersion ? {'version': version} : details),
              },
            }),
          )
          .timeout(const Duration(seconds: 10));
    } on Object catch (e) {
      debugPrint('Compteur injoignable : $e');
    }
  }
}
