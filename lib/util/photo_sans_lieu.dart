import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Une photo débarrassée de ce que l'appareil y avait noté.
class PhotoNettoyee {
  const PhotoNettoyee({
    required this.octets,
    required this.extension,
    this.lieu,
    this.appareil,
    this.prise,
    this.refaite = false,
  });

  final Uint8List octets;

  /// `jpg` ou `png`.
  final String extension;

  /// L'endroit qui était écrit dans la photo (latitude, longitude).
  final (double, double)? lieu;
  final String? appareil;
  final String? prise;

  /// Convertie dans un autre format : rien n'a suivi, mais on ne sait pas ce
  /// que l'original contenait.
  final bool refaite;

  bool get rienTrouve => lieu == null && appareil == null && prise == null;
}

/// Le format n'est ni JPEG ni PNG : il faut d'abord convertir la photo.
class FormatInconnu implements Exception {
  const FormatInconnu();
}

/// Retire d'une photo le lieu, la date, l'appareil et les autres notes
/// cachées, sans toucher à l'image elle-même : aucune perte de qualité.
///
/// Le même nettoyage existe pour le menu Partager de l'iPhone, dans
/// `ios/PartagerLabo/PhotoSansLieu.swift`.
PhotoNettoyee retirerLieu(Uint8List octets) {
  if (octets.length > 3 && octets[0] == 0xFF && octets[1] == 0xD8) {
    return _jpeg(octets);
  }
  if (octets.length > 8 && _commencePar(octets, 0, _signaturePng)) {
    return _png(octets);
  }
  throw const FormatInconnu();
}

const _signaturePng = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

PhotoNettoyee _jpeg(Uint8List o) {
  final exif = img.decodeJpgExif(o);
  final sortie = BytesBuilder(copy: false)..add([0xFF, 0xD8]);

  // Le sens de la photo est la seule note qui serve à l'afficher.
  final sens = exif?.imageIfd.orientation ?? 1;
  if (sens > 1 && sens <= 8) sortie.add(_exifSens(sens));

  var i = 2;
  while (i + 4 <= o.length) {
    if (o[i] != 0xFF) {
      // Octet de remplissage entre deux segments.
      i++;
      continue;
    }
    final marque = o[i + 1];
    if (marque == 0xFF) {
      i++;
      continue;
    }
    if (marque == 0xD9) break;
    final longueur = (o[i + 2] << 8) | o[i + 3];
    final fin = i + 2 + longueur;
    if (longueur < 2 || fin > o.length) break;
    if (_utile(o, i, marque)) sortie.add(Uint8List.sublistView(o, i, fin));
    i = fin;
    if (marque == 0xDA) {
      // Données de l'image : elles courent jusqu'au prochain vrai marqueur.
      final debut = i;
      while (i + 1 < o.length &&
          !(o[i] == 0xFF &&
              o[i + 1] != 0x00 &&
              o[i + 1] != 0xFF &&
              (o[i + 1] < 0xD0 || o[i + 1] > 0xD7))) {
        i++;
      }
      if (i + 1 >= o.length) i = o.length;
      sortie.add(Uint8List.sublistView(o, debut, i));
    }
  }
  // Ce qui suit la fin de l'image (vignette, seconde photo) reste dehors.
  sortie.add([0xFF, 0xD9]);

  return PhotoNettoyee(
    octets: sortie.takeBytes(),
    extension: 'jpg',
    lieu: exif == null ? null : _lieu(exif),
    appareil: _texte(exif?.imageIfd.model),
    prise: _texte(exif?.exifIfd[0x9003]?.toString()),
  );
}

/// Les segments APP portent les notes (EXIF, XMP, IPTC). On garde le profil
/// de couleurs, la marque d'Adobe et l'en-tête JFIF ; les commentaires sautent.
bool _utile(Uint8List o, int i, int marque) {
  if (marque == 0xFE) return false;
  if (marque < 0xE0 || marque > 0xEF) return true;
  if (marque == 0xE0) return _commencePar(o, i + 4, ascii.encode('JFIF'));
  if (marque == 0xE2) {
    return _commencePar(o, i + 4, ascii.encode('ICC_PROFILE'));
  }
  return marque == 0xEE;
}

/// Un EXIF réduit à une ligne : l'orientation.
List<int> _exifSens(int sens) => [
  0xFF, 0xE1, 0x00, 0x22, // segment APP1, 34 octets
  0x45, 0x78, 0x69, 0x66, 0x00, 0x00, // « Exif »
  0x4D, 0x4D, 0x00, 0x2A, 0x00, 0x00, 0x00, 0x08, // en-tête TIFF
  0x00, 0x01, // une seule entrée
  0x01, 0x12, 0x00, 0x03, 0x00, 0x00, 0x00, 0x01, 0x00, sens, 0x00, 0x00,
  0x00, 0x00, 0x00, 0x00, // pas d'autre bloc
];

PhotoNettoyee _png(Uint8List o) {
  final sortie = BytesBuilder(copy: false)..add(Uint8List.sublistView(o, 0, 8));
  final vue = ByteData.sublistView(o);
  img.ExifData? exif;
  var i = 8;
  while (i + 12 <= o.length) {
    final longueur = vue.getUint32(i);
    final fin = i + 12 + longueur;
    if (fin > o.length) break;
    final type = ascii.decode(o.sublist(i + 4, i + 8), allowInvalid: true);
    if (type == 'eXIf') {
      exif = img.ExifData.fromInputBuffer(
        img.InputBuffer(o.sublist(i + 8, i + 8 + longueur), bigEndian: true),
      );
    } else if (!const {'tEXt', 'zTXt', 'iTXt', 'tIME'}.contains(type)) {
      sortie.add(Uint8List.sublistView(o, i, fin));
    }
    i = fin;
    if (type == 'IEND') break;
  }
  return PhotoNettoyee(
    octets: sortie.takeBytes(),
    extension: 'png',
    lieu: exif == null ? null : _lieu(exif),
    appareil: _texte(exif?.imageIfd.model),
    prise: _texte(exif?.exifIfd[0x9003]?.toString()),
  );
}

(double, double)? _lieu(img.ExifData exif) {
  // Numéros des champs GPS de la norme EXIF.
  double? degres(int cle, int sens, String negatif) {
    final v = exif.gpsIfd[cle];
    if (v == null || v.length < 3) return null;
    final d = v.toDouble() + v.toDouble(1) / 60 + v.toDouble(2) / 3600;
    if (!d.isFinite) return null;
    return _texte(exif.gpsIfd[sens]?.toString()) == negatif ? -d : d;
  }

  final lat = degres(0x0002, 0x0001, 'S');
  final lon = degres(0x0004, 0x0003, 'W');
  return lat == null || lon == null || (lat == 0 && lon == 0)
      ? null
      : (lat, lon);
}

String? _texte(String? v) {
  final t = v?.replaceAll('\u0000', '').trim() ?? '';
  return t.isEmpty ? null : t;
}

bool _commencePar(Uint8List o, int depart, List<int> attendu) {
  if (depart + attendu.length > o.length) return false;
  for (var i = 0; i < attendu.length; i++) {
    if (o[depart + i] != attendu[i]) return false;
  }
  return true;
}
