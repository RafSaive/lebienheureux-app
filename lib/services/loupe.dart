import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Ce que la loupe anti-arnaque reçoit : un texte, le même avec ses liens
/// cachés, ou une image. Tout reste sur le téléphone.
///
/// L'analyse elle-même est la page `assets/loupe/loupe.html`, la même que sur
/// le site, fabriquée par `loupe/construire.js`.
abstract final class Loupe {
  static const canal = MethodChannel('be.lebienheureux/loupe');

  /// Le presse-papiers entier : Flutter n'en donne que le texte, et les liens
  /// cachés d'un e-mail sont dans sa version HTML.
  static Future<Map<String, Object?>> coller() async {
    Map<String, Object?>? contenu;
    try {
      contenu = await canal.invokeMapMethod<String, Object?>('coller');
    } on MissingPluginException {
      // Tests.
    }
    if (contenu?['image'] case final String chemin) return image(chemin);
    if (contenu != null && contenu.isNotEmpty) return contenu;
    final texte = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    return {'texte': ?texte};
  }

  /// Une capture choisie dans les photos ; vide si le lecteur renonce.
  static Future<Map<String, Object?>> choisir() async {
    final photo = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    );
    return photo == null ? const {} : image(photo.path);
  }

  /// L'image pour la page et, sur iPhone, ce qu'Apple y a lu. Sur Android, la
  /// page lit elle-même.
  static Future<Map<String, Object?>> image(String chemin) async {
    try {
      final (adresse, lu) = await (_adresse(chemin), _lire(chemin)).wait;
      return {'image': adresse, ...?lu};
    } on Object {
      // Une image illisible : la page le dit, avec ses mots.
      return {'image': 'data:,'};
    }
  }

  /// L'image de la page, remise dans un fichier que la messagerie peut joindre.
  static Future<String?> piece(String? adresse) async {
    if (adresse == null) return null;
    final type = RegExp('^data:image/(png|jpeg);base64,').firstMatch(adresse);
    if (type == null) return null;
    final dossier = await getTemporaryDirectory();
    final fichier = File('${dossier.path}/message-suspect.${type[1]}');
    await fichier.writeAsBytes(base64Decode(adresse.substring(type.end)));
    return fichier.path;
  }

  static Future<Map<String, Object?>?> _lire(String chemin) async {
    try {
      return await canal.invokeMapMethod<String, Object?>('lire', chemin);
    } on MissingPluginException {
      return null;
    }
  }

  /// Assez large pour lire les petits caractères, assez légère pour la page.
  static const _largeur = 1400;

  static Future<String> _adresse(String chemin) async {
    final tampon = await ui.ImmutableBuffer.fromUint8List(
      await File(chemin).readAsBytes(),
    );
    final codec = await ui.instantiateImageCodecWithSize(
      tampon,
      getTargetSize: (l, _) => ui.TargetImageSize(width: math.min(l, _largeur)),
    );
    final image = (await codec.getNextFrame()).image;
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    codec.dispose();
    return 'data:image/png;base64,${base64Encode(png!.buffer.asUint8List())}';
  }
}
