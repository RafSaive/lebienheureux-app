import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';

import '../models/echeance.dart';
import '../state/dossiers_controller.dart';
import '../state/edition_controller.dart';
import '../state/horloge.dart';
import '../util/dates.dart';
import 'pause.dart';
import 'une_widget.dart';

/// Les widgets de l'écran d'accueil et de l'écran verrouillé.
enum PetitWidget {
  une(
    'La une',
    'Le dernier article à la une, avec sa photo.',
    'UneWidget',
    'UneWidgetProvider',
  ),
  pause(
    'Votre pause est prête',
    'Les titres du moment, et combien de temps ça prend.',
    'PauseWidget',
    'PauseWidgetProvider',
  ),
  echeance(
    'La prochaine échéance',
    'La date à ne pas rater, et le geste à faire.',
    'EcheanceWidget',
    'EcheanceWidgetProvider',
  ),
  dossier(
    'Un dossier suivi',
    'Son chiffre du moment, ou son dernier fait.',
    'DossierWidget',
    'DossierWidgetProvider',
  );

  const PetitWidget(this.nom, this.texte, this.ios, this.android);

  final String nom;
  final String texte;

  /// `kind` WidgetKit et classe Android.
  final String ios;
  final String android;

  String get classeAndroid => 'be.lebienheureux.lebienheureux.$android';
}

/// Donne aux widgets ce que l'app sait déjà. « La une » se débrouille seule ;
/// les trois autres lisent un petit texte déposé ici, sur le téléphone.
class PetitsWidgets {
  /// Espace partagé entre l'app et ses widgets sur iPhone.
  static const groupe = 'group.be.lebienheureux.lebienheureux';

  final _derniers = <PetitWidget, String>{};
  bool _groupePose = false;
  String? _edition;

  static bool get _possible =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Ne réveille que les widgets dont le contenu a changé.
  Future<void> publier({
    required Pause? pause,
    required Moment moment,
    required Echeance? echeance,
    required Dossier? dossier,
  }) async {
    if (!_possible) return;
    await _deposer(PetitWidget.pause, contenuPause(pause, moment));
    await _deposer(PetitWidget.echeance, contenuEcheance(echeance));
    await _deposer(PetitWidget.dossier, contenuDossier(dossier));
  }

  /// Le bouton « Écouter l'édition », sur iPhone et dans CarPlay.
  Future<void> publierEdition(EditionController edition) async {
    if (!_possible || defaultTargetPlatform != TargetPlatform.iOS) return;
    final contenu = jsonEncode(contenuEdition(edition));
    if (_edition == contenu) return;
    try {
      await _poserGroupe();
      await HomeWidget.saveWidgetData<String>('edition', contenu);
      await HomeWidget.updateWidget(iOSName: 'EditionWidget');
      _edition = contenu;
    } on PlatformException catch (e) {
      debugPrint('Widget édition : $e');
    } on MissingPluginException {
      // Tests.
    }
  }

  static Map<String, Object?> contenuEdition(EditionController c) =>
      switch (c.edition) {
        null => {'titre': ''},
        final e => {
          'titre': 'L’édition du ${jourMois(e.jour)}',
          'detail': '${c.articles.length} sujets, ${c.minutes} min',
          'jusqua':
              e.jour.add(EditionController.peremption).millisecondsSinceEpoch /
              1000,
        },
      };

  Future<void> _poserGroupe() async {
    if (_groupePose) return;
    await HomeWidget.setAppGroupId(groupe);
    _groupePose = true;
  }

  Future<void> _deposer(PetitWidget w, Map<String, Object?> contenu) async {
    final texte = jsonEncode(contenu);
    if (_derniers[w] == texte) return;
    try {
      await _poserGroupe();
      await HomeWidget.saveWidgetData<String>(w.name, texte);
      await HomeWidget.updateWidget(
        iOSName: w.ios,
        qualifiedAndroidName: w.classeAndroid,
      );
      _derniers[w] = texte;
    } on PlatformException catch (e) {
      debugPrint('Widget ${w.name} : $e');
    } on MissingPluginException {
      // Tests.
    }
  }

  static Map<String, Object?> contenuPause(Pause? p, Moment moment) => {
    'edition': moment.libelle,
    // Vide tant que l'app n'a rien reçu : le widget garde sa phrase d'attente.
    'annonce': p?.annonce ?? '',
    'titres': [
      for (final a in (p?.articles ?? const []).take(3))
        a.mark.isEmpty ? a.title : '${a.mark} ${a.title}',
    ],
  };

  static Map<String, Object?> contenuEcheance(Echeance? e) => e == null
      ? {'titre': ''}
      : {
          'titre': e.titre,
          'mois': e.mois,
          'jour': e.jour,
          'enClair': e.enClair,
          // Le widget se vide tout seul une fois la date passée.
          'limite': e.limite.toIso8601String().substring(0, 10),
        };

  static Map<String, Object?> contenuDossier(Dossier? d) => d == null
      ? {'nom': ''}
      : {
          'id': d.id,
          'nom': d.nom,
          'compteur': d.categorie.compteur,
          'legende': d.categorie.compteurLegende,
          'fait': d.etat.faits.firstOrNull ?? d.etat.intro,
          'nouveautes': d.nouveautes + d.nouveauxEpisodes,
        };

  /// Le lecteur a-t-il posé un des widgets que l'app doit nourrir ?
  static Future<bool> poses() async {
    if (!_possible) return false;
    try {
      final poses = await HomeWidget.getInstalledWidgets();
      return poses.any(
        (i) => PetitWidget.values.any(
          (w) =>
              w != PetitWidget.une &&
              (i.iOSKind == w.ios ||
                  (i.androidClassName?.endsWith('.${w.android}') ?? false)),
        ),
      );
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Android sait poser un widget sur demande ; sur iPhone, c'est au lecteur
  /// de le faire, et l'app montre comment.
  static Future<bool> peutPoser() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await HomeWidget.isRequestPinWidgetSupported() ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<void> poser(PetitWidget w) =>
      HomeWidget.requestPinWidget(qualifiedAndroidName: w.classeAndroid);

  /// Le lien d'un widget touché : `lebienheureux://pause`, `…/dossier/45`…
  static Future<Uri?> lienDeLancement() => UneWidget.initialLaunch();
  static Stream<Uri?> get liens => UneWidget.clicks;
}
