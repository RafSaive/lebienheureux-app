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
}
