import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../models/article.dart';

/// Pourquoi on écrit au capybara.
enum Motif {
  question(
    'Poser une question',
    'Question',
    'Votre question peut devenir un article du Courrier du capybara, sans '
        'votre nom, sauf si vous le demandez.',
    'Ma question :',
  ),
  erreur(
    'Signaler une erreur',
    'Erreur',
    'Merci d’avance. Une erreur confirmée est corrigée dans l’article, avec '
        'la date.',
    'Le passage concerné, et ce qui ne va pas :',
  ),
  alerte(
    'Lancer une alerte',
    'Alerte',
    'Une arnaque, une panne, un changement que personne n’a annoncé : '
        'racontez ce que vous voyez, et depuis quand.',
    'Ce que je vois, où et depuis quand :',
  );

  const Motif(this.titre, this.sujet, this.explication, this.amorce);

  final String titre;
  final String sujet;
  final String explication;
  final String amorce;
}

/// Prépare l'e-mail et l'ouvre dans la messagerie du lecteur. C'est lui qui
/// l'envoie : l'app n'écrit jamais à sa place.
abstract final class Courrier {
  static const canal = MethodChannel('be.lebienheureux/courrier');

  static String sujet(Motif motif, Article? a) =>
      a == null ? motif.sujet : '${motif.sujet} : ${a.title}';

  static String texte(Motif motif, Article? a, {String? appareil}) => [
    'Bonjour,',
    '',
    motif.amorce,
    '',
    '',
    '',
    if (a != null) 'Article : ${a.link}',
    if (appareil != null) 'Téléphone : $appareil',
  ].join('\n');

  /// « iPhone 18 Pro, iOS 27.3.1, app 1.1.0 »
  static Future<String> appareil() async {
    final app = (await PackageInfo.fromPlatform()).version;
    final infos = DeviceInfoPlugin();
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final i = await infos.iosInfo;
      return '${i.modelName}, ${i.systemName} ${i.systemVersion}, app $app';
    }
    final a = await infos.androidInfo;
    return '${a.manufacturer} ${a.model}, Android ${a.version.release}, '
        'app $app';
  }

  /// Faux si aucune messagerie n'est installée.
  static Future<bool> ecrire({
    required String sujet,
    required String texte,
    String? piece,
  }) async {
    try {
      final ouvert = await canal.invokeMethod<bool>('composer', {
        'a': AppConfig.adresseCapybara,
        'sujet': sujet,
        'texte': texte,
        'piece': piece,
      });
      if (ouvert ?? false) return true;
    } on PlatformException catch (e) {
      debugPrint('Courrier : $e');
    } on MissingPluginException {
      // Tests, ou plateforme sans pont natif.
    }
    // Sans messagerie du système, une autre app répond peut-être à mailto.
    try {
      return await launchUrl(
        Uri(
          scheme: 'mailto',
          path: AppConfig.adresseCapybara,
          query:
              'subject=${Uri.encodeComponent(sujet)}'
              '&body=${Uri.encodeComponent(texte)}',
        ),
      );
    } on PlatformException {
      return false;
    }
  }
}
