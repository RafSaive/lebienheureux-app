import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:lebienheureux/util/nettoyeur.dart';
import 'package:lebienheureux/util/photo_sans_lieu.dart';

void main() {
  group('Le nettoyeur de liens', () {
    // Les mêmes cas vérifient la version iPhone (ios/RunnerTests).
    final cas = (jsonDecode(
      File('test/nettoyeur_cas.json').readAsStringSync(),
    ) as List).cast<Map<String, dynamic>>();

    for (final c in cas) {
      test(c['texte'] as String, () {
        final lien = nettoyerLien(c['texte'] as String);
        expect(lien?.propre.toString(), c['propre']);
        if (lien == null) return;
        expect(lien.site, c['site']);
        expect([for (final t in lien.retires) t.nom], c['retires'] ?? isEmpty);
        expect([for (final (nom, _) in lien.gardes) nom], c['gardes'] ?? []);
        expect(lien.inconnus, c['inconnus'] ?? isEmpty);
        expect(lien.notes, hasLength(c['notes'] as int? ?? 0));
        expect(lien.raccourci, c['raccourci'] ?? false);
      });
    }
  });

  group('Retirer le lieu d’une photo', () {
    img.Image photo() {
      final image = img.Image(width: 40, height: 30);
      img.fill(image, color: img.ColorRgb8(150, 0, 0));
      image.exif.imageIfd
        ..orientation = 6
        ..model = 'iPhone 18 Pro';
      image.exif.exifIfd[0x9003] = img.IfdValueAscii('2026:12:24 19:44:00');
      image.exif.gpsIfd
        ..[1] = img.IfdValueAscii('N')
        ..[2] = _degres(50, 37, 28.2)
        ..[3] = img.IfdValueAscii('E')
        ..[4] = _degres(5, 34, 0);
      return image;
    }

    test('d’un JPEG, sans toucher à l’image ni à son sens', () {
      final original = img.encodeJpg(photo());
      final propre = retirerLieu(original);

      expect(propre.lieu?.$1, closeTo(50.6245, 0.001));
      expect(propre.lieu?.$2, closeTo(5.5667, 0.001));
      expect(propre.appareil, contains('iPhone 18 Pro'));
      expect(propre.prise, contains('2026:12:24'));

      final reste = img.decodeJpgExif(propre.octets);
      expect(reste?.imageIfd.orientation, 6);
      expect(reste?.imageIfd.model, isNull);
      expect(reste?.gpsIfd.isEmpty ?? true, isTrue);
      expect(latin1.decode(propre.octets), isNot(contains('iPhone')));

      // Les données de l'image sont recopiées à l'octet près.
      expect(_image(propre.octets), _image(original));
      expect(retirerLieu(propre.octets).rienTrouve, isTrue);
    });

    test('d’un PNG', () {
      final propre = retirerLieu(img.encodePng(photo()));
      expect(propre.extension, 'png');
      expect(latin1.decode(propre.octets), isNot(contains('eXIf')));
      expect(img.decodePng(propre.octets)?.width, 40);
    });

    test('un autre format passe par le téléphone', () {
      expect(
        () => retirerLieu(Uint8List.fromList(List.filled(64, 1))),
        throwsA(isA<FormatInconnu>()),
      );
    });
  });
}

img.IfdValue _degres(int d, int m, double s) => img.IfdValueRational.list([
  img.Rational(d, 1),
  img.Rational(m, 1),
  img.Rational((s * 100).round(), 100),
]);

/// Tout ce qui suit le début des données (« SOS ») d'un JPEG.
Uint8List _image(Uint8List o) {
  for (var i = 0; i + 1 < o.length; i++) {
    if (o[i] == 0xFF && o[i + 1] == 0xDA) return Uint8List.sublistView(o, i);
  }
  return Uint8List(0);
}
