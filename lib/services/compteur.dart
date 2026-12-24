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
/// Il ajoute des unités à l'Umami du site (ouvertures, articles, écoutes…),
/// sans identifiant, sans modèle de téléphone et sans rien de ce que le
/// lecteur a coché ou écrit. C'est le téléphone qui sait s'il a déjà été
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

  /// Ce que le téléphone retient pour ne pas compter deux fois.
  late final Map<String, dynamic> _notes = switch (_store.lire(_cle)) {
    final Map<dynamic, dynamic> m => {...m.cast<String, dynamic>()},
    _ => {},
  };

  bool _ouvert = false;
  DateTime? _partiLe;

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

    _evenement('app-ouverte');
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
  void quitter() => _partiLe = _maintenant();

  /// Un article compte à la même adresse que sur le site : l'Umami donne le
  /// total, et l'étiquette sépare l'app du site.
  void article(Article a) =>
      _envoyer(url: Uri.parse(a.link).path, titre: a.title);

  /// Un écran de l'app : `pause`, `dossiers`, `secours`…
  void ecran(String nom) => _envoyer(url: '/app/$nom');

  /// Une pause lue en entier, comptée une fois.
  void pauseFinie(int minutes, Iterable<int> articles) {
    final signature = articles.join(',');
    if (!_permis || _notes['pause'] == signature) return;
    _noter({'pause': signature});
    _evenement('pause-finie', {'minutes': minutes});
  }

  void ecoute({required bool voixDuJournal}) =>
      _evenement('ecoute', {'voix': voixDuJournal ? 'Estelle' : 'téléphone'});

  void partage(String quoi) => _evenement('partage', {'quoi': quoi});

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

  void _evenement(String nom, [Map<String, Object>? details]) =>
      _envoyer(url: '/app', nom: nom, details: details);

  Future<void> _envoyer({
    required String url,
    String? titre,
    String? nom,
    Map<String, Object>? details,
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
                'data': ?details,
              },
            }),
          )
          .timeout(const Duration(seconds: 10));
    } on Object catch (e) {
      debugPrint('Compteur injoignable : $e');
    }
  }
}
