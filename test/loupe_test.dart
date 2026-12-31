import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:lebienheureux/screens/loupe_screen.dart';
import 'package:lebienheureux/services/courrier.dart';
import 'package:lebienheureux/services/loupe.dart';
import 'package:lebienheureux/widgets/barre_ecoute.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

import 'fixtures.dart';

void main() {
  final messager =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  late FausseWeb web;

  setUp(() {
    mockHomeWidget();
    WebViewPlatform.instance = web = FausseWeb();
  });
  tearDown(() => messager.setMockMethodCallHandler(Loupe.canal, null));

  /// Ce que l'app a dit à la page : la fonction, et ce qu'elle lui donne.
  List<(String, String)> dits() => [
    for (final js in web.page!.scripts)
      if (RegExp(r'^loupeApp\.(\w+)\((.*)\);$').firstMatch(js) case final m?)
        (m.group(1)!, m.group(2)!),
  ];

  Future<void> ouvrir(WidgetTester t, {String? texte}) async {
    await lancer(t, client: fakeWordPress([[]]));
    t
        .state<NavigatorState>(find.byType(Navigator).first)
        .push(
          MaterialPageRoute<void>(builder: (_) => LoupeScreen(texte: texte)),
        );
    await t.pumpAndSettle();
    web.page!.parler({'id': 1, 'quoi': 'pret'});
    await t.pumpAndSettle();
  }

  testWidgets('un message partagé arrive dans la page', (t) async {
    await ouvrir(t, texte: 'Payez ici\u2028</script>');
    expect(web.page!.fichier, 'assets/loupe/loupe.html');
    expect(
      [for (final (quoi, _) in dits()) quoi],
      ['theme', 'recevoir', 'reponse'],
    );
    // La fin de ligne exotique ne coupe pas le script.
    expect(dits()[1].$2, isNot(contains('\u2028')));
    expect(jsonDecode(dits()[1].$2), {'texte': 'Payez ici\u2028</script>'});
    expect(find.byType(BarreEcoute), findsWidgets);
  });

  testWidgets('« Coller » garde les liens cachés', (t) async {
    const contenu = {
      'texte': 'Ouvrir',
      'html': '<a href="https://a.be">Ouvrir</a>',
    };
    messager.setMockMethodCallHandler(Loupe.canal, (_) async => contenu);
    await ouvrir(t);
    web.page!.parler({'id': 7, 'quoi': 'coller'});
    await t.pumpAndSettle();
    final (quoi, valeur) = dits().last;
    expect(quoi, 'reponse');
    expect(jsonDecode('[$valeur]'), [7, contenu]);
  });

  testWidgets('« Transférez-le » ouvre un e-mail, avec la capture', (t) async {
    final dossier = Directory.systemTemp.createTempSync('loupe');
    addTearDown(() => dossier.deleteSync(recursive: true));
    const dossiers = MethodChannel('plugins.flutter.io/path_provider');
    MethodCall? demande;
    messager
      ..setMockMethodCallHandler(dossiers, (_) async => dossier.path)
      ..setMockMethodCallHandler(Courrier.canal, (appel) async {
        demande = appel;
        return true;
      });
    addTearDown(
      () => messager
        ..setMockMethodCallHandler(dossiers, null)
        ..setMockMethodCallHandler(Courrier.canal, null),
    );
    await ouvrir(t);
    await t.runAsync(() async {
      web.page!.parler({
        'id': 8,
        'quoi': 'signaler',
        'a': 'suspect@safeonweb.be',
        'objet': 'Message suspect',
        'texte': 'Voici un message suspect.',
        'image': 'data:image/png;base64,${base64Encode([1, 2, 3])}',
      });
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await t.pumpAndSettle();
    expect(demande?.arguments, {
      'a': 'suspect@safeonweb.be',
      'sujet': 'Message suspect',
      'texte': 'Voici un message suspect.',
      'piece': '${dossier.path}/message-suspect.png',
    });
    expect(File('${dossier.path}/message-suspect.png').readAsBytesSync(), [
      1,
      2,
      3,
    ]);
    expect(dits().last, ('reponse', '8, true'));
  });

  testWidgets('la page ne mène nulle part', (t) async {
    await ouvrir(t);
    Future<NavigationDecision> aller(String url) async =>
        web.page!.gardien!(NavigationRequest(url: url, isMainFrame: true));
    expect(await aller('https://exemple.be/'), NavigationDecision.prevent);
    expect(await aller('file:///loupe.html'), NavigationDecision.navigate);
  });

  test('une capture se réduit avant d’aller dans la page', () async {
    final dossier = Directory.systemTemp.createTempSync('loupe');
    addTearDown(() => dossier.deleteSync(recursive: true));
    final capture = File('${dossier.path}/capture.png')
      ..writeAsBytesSync(img.encodePng(img.Image(width: 2000, height: 1000)));
    messager.setMockMethodCallHandler(
      Loupe.canal,
      (appel) async => appel.arguments == capture.path
          ? {
              'lignes': [
                {'t': 'bpost', 'x0': 0.1, 'x1': 0.2, 'y0': 0.1, 'y1': 0.2},
              ],
              'codes': <String>[],
            }
          : null,
    );
    final lu = await Loupe.image(capture.path);
    final png = base64Decode((lu['image']! as String).split(',').last);
    final petite = img.decodePng(png)!;
    expect((petite.width, petite.height), (1400, 700));
    expect(lu['lignes'], hasLength(1));
  });

  test('une image illisible se dit dans la page', () async {
    expect(await Loupe.image('/nulle/part.png'), {'image': 'data:,'});
  });

  test('la page de l’app ne charge rien et reste d’un seul tenant', () {
    final page = File('assets/loupe/loupe.html').readAsStringSync();
    expect(page, isNot(contains('—')));
    expect(
      RegExp(r'<(script|link|img|iframe)[^>]*(src|href)=').hasMatch(page),
      isFalse,
    );
    expect(
      RegExp(r'fetch\(|XMLHttpRequest|sendBeacon').hasMatch(page),
      isFalse,
    );
  });
}

/// Une page web qui note ce qu'on lui dit.
class FausseWeb extends WebViewPlatform {
  FaussePage? page;

  @override
  PlatformWebViewController createPlatformWebViewController(
    PlatformWebViewControllerCreationParams params,
  ) => page = FaussePage(params);

  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(
    PlatformNavigationDelegateCreationParams params,
  ) => FauxGardien(params);

  @override
  PlatformWebViewWidget createPlatformWebViewWidget(
    PlatformWebViewWidgetCreationParams params,
  ) => FausseVue(params);
}

class FaussePage extends PlatformWebViewController {
  FaussePage(super.params) : super.implementation();

  final scripts = <String>[];
  String? fichier;
  NavigationRequestCallback? gardien;
  late JavaScriptChannelParams _fil;

  void parler(Map<String, Object?> demande) =>
      _fil.onMessageReceived(JavaScriptMessage(message: jsonEncode(demande)));

  @override
  Future<void> setJavaScriptMode(JavaScriptMode mode) async {}
  @override
  Future<void> setBackgroundColor(Color color) async {}
  @override
  Future<void> addJavaScriptChannel(JavaScriptChannelParams fil) async =>
      _fil = fil;
  @override
  Future<void> setPlatformNavigationDelegate(
    PlatformNavigationDelegate delegue,
  ) async => gardien = (delegue as FauxGardien).demande;
  @override
  Future<void> loadFlutterAsset(String key) async => fichier = key;
  @override
  Future<void> runJavaScript(String javaScript) async =>
      scripts.add(javaScript);
}

class FauxGardien extends PlatformNavigationDelegate {
  FauxGardien(super.params) : super.implementation();

  NavigationRequestCallback? demande;

  @override
  Future<void> setOnNavigationRequest(NavigationRequestCallback f) async =>
      demande = f;
}

class FausseVue extends PlatformWebViewWidget {
  FausseVue(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
