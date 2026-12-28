import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lebienheureux/avis/avertisseur.dart';
import 'package:lebienheureux/services/portier.dart';

class _EnPanne extends AvertisseurMuet {
  @override
  Future<Uri?> lienDeLancement() => throw StateError('invalid_icon');
}

void main() {
  final messager =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;

  test('des notifications en panne laissent passer le menu Partager', () async {
    messager
      ..setMockMethodCallHandler(
        const MethodChannel('home_widget'),
        (_) async => null,
      )
      ..setMockMethodCallHandler(
        Portier.canal,
        (_) async => {'texte': 'https://exemple.be/?utm_source=x'},
      );
    final entrees = <Entree>[];
    Portier(_EnPanne(), entrees.add);
    await pumpEventQueue();
    expect(entrees.single, isA<EntreeTexte>());
  });

  test('« Arnaque ou pas ? » mène à la loupe, « Nettoyer » au Labo', () async {
    messager.setMockMethodCallHandler(
      const MethodChannel('home_widget'),
      (_) async => null,
    );
    for (final (recu, loupe) in [
      ({'texte': 'Votre colis est retenu', 'outil': 'loupe'}, true),
      ({'image': '/tmp/capture', 'outil': 'loupe'}, true),
      ({'texte': 'https://exemple.be/'}, false),
      ({'image': '/tmp/photo'}, false),
    ]) {
      messager.setMockMethodCallHandler(Portier.canal, (_) async => recu);
      final entrees = <Entree>[];
      Portier(AvertisseurMuet(), entrees.add);
      await pumpEventQueue();
      expect(switch (entrees.single) {
        EntreeTexte(loupe: final l) || EntreeImage(loupe: final l) => l,
        _ => null,
      }, loupe);
    }
  });
}
