import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lebienheureux/app.dart';
import 'package:lebienheureux/avis/avertisseur.dart';
import 'package:lebienheureux/ecoute/lecteur.dart';
import 'package:lebienheureux/ecoute/moteur_vocal.dart';
import 'package:lebienheureux/models/article.dart';
import 'package:lebienheureux/models/echeance.dart';
import 'package:lebienheureux/services/lexique.dart';
import 'package:lebienheureux/services/wp_api.dart';
import 'package:lebienheureux/state/reglages.dart';
import 'package:lebienheureux/telephone.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Un `post` au format de l'API REST WordPress avec `_embed`, calqué sur
/// les réponses de lebienheureux.be.
Map<String, dynamic> wpPost({
  required int id,
  String title = 'Titre',
  String category = 'Actualit&eacute;s',
  int categoryId = 1,
  String? imageUrl,
  String? content,
  DateTime? date,
  DateTime? modified,
  Map<String, Object?> meta = const {},
  List<int> tags = const [],
}) => {
  'id': id,
  'date_gmt': _gmt(date ?? DateTime.utc(2026, 10, 20, 6, 30)),
  'modified_gmt': _gmt(modified ?? date ?? DateTime.utc(2026, 10, 20, 6, 30)),
  'categories': [categoryId],
  'tags': tags,
  'meta': meta,
  'link': 'https://lebienheureux.be/2026/10/article-$id/',
  'title': {'rendered': title},
  'excerpt': {
    'rendered': '<p>R&eacute;sum&eacute; de l&#8217;article $id</p>\n',
  },
  'content': {
    'rendered':
        content ??
        '<p class="wp-block-paragraph">Contenu <strong>complet</strong> $id</p>'
            '<h2 class="wp-block-heading">Intertitre</h2><p>Suite.</p>',
  },
  '_embedded': {
    if (imageUrl != null)
      'wp:featuredmedia': [
        {
          'source_url': '$imageUrl-full.jpg',
          'alt_text': 'Une photo',
          'caption': {'rendered': '<p>Photo &copy; Wikimedia</p>\n'},
          'media_details': {
            'sizes': {
              'lbn_une': {'source_url': '$imageUrl-une.jpg'},
              'lbn_cote': {'source_url': '$imageUrl-cote.jpg'},
              'large': {'source_url': '$imageUrl-large.jpg'},
            },
          },
        },
      ],
    'wp:term': [
      [
        {'id': categoryId, 'name': category, 'taxonomy': 'category'},
      ],
      [
        {'id': 9, 'name': 'Bruxelles', 'taxonomy': 'post_tag'},
      ],
    ],
  },
};

String _gmt(DateTime d) => d.toUtc().toIso8601String().substring(0, 19);

const wpCategories = [
  {
    'id': 1,
    'name': 'Actualit&eacute;s',
    'slug': 'actualites',
    'count': 249,
    'parent': 0,
  },
  {
    'id': 4,
    'name': 'Bien expliqu&eacute;',
    'slug': 'bien-explique',
    'count': 75,
    'parent': 0,
  },
  {'id': 5, 'name': 'Pratique', 'slug': 'pratique', 'count': 61, 'parent': 0},
  {
    'id': 9,
    'name': 'IA, encore!',
    'slug': 'ia-encore',
    'count': 35,
    'parent': 0,
  },
  {'id': 19, 'name': 'Dossiers', 'slug': 'dossiers', 'count': 0, 'parent': 0},
  {
    'id': 20,
    'name': 'Satellites',
    'slug': 'satellites',
    'count': 4,
    'parent': 19,
  },
  {'id': 6, 'name': 'Vide', 'slug': 'vide', 'count': 0, 'parent': 0},
];

/// Faux serveur WordPress. `pages[n]` est la liste renvoyée pour la page n+1
/// du fil général ; [byCategory] donne les articles d'une rubrique.
MockClient fakeWordPress(
  List<List<Map<String, dynamic>>> pages, {
  Map<int, List<Map<String, dynamic>>> byCategory = const {},
  List<Map<String, dynamic>> extra = const [],
  List<Map<String, dynamic>> media = const [],
  List<Uri>? requests,
}) {
  return MockClient((req) async {
    requests?.add(req.url);
    final q = req.url.queryParameters;
    if (req.url.path.endsWith('/categories')) {
      return _json(wpCategories);
    }
    if (req.url.path.endsWith('/media')) return _json(media);
    if (req.url.path.endsWith('/pages')) {
      return _json([
        if (q['slug'] == 'a-propos')
          {
            'title': {'rendered': '&Agrave; propos'},
            'content': {
              'rendered': '<p>Un journal tech, le temps d&#8217;une pause.</p>',
            },
            'link': 'https://lebienheureux.be/a-propos/',
          },
      ]);
    }
    final single = RegExp(r'/posts/(\d+)$').firstMatch(req.url.path);
    if (single != null) {
      final id = int.parse(single.group(1)!);
      for (final post in [
        ...pages.expand((p) => p),
        ...byCategory.values.expand((p) => p),
        ...extra,
      ]) {
        if (post['id'] == id) return _json(post);
      }
      return http.Response('{"code":"rest_post_invalid_id"}', 404);
    }
    if (q['orderby'] == 'modified') {
      String modifie(Map<String, dynamic> p) => '${p['modified_gmt']}';
      final tous = [
        for (final post in [...pages.expand((p) => p), ...extra])
          if (modifie(post).compareTo(q['modified_after'] ?? '') >= 0) post,
      ]..sort((a, b) => modifie(b).compareTo(modifie(a)));
      final parPage = int.parse(q['per_page']!);
      return _json(
        tous
            .skip((int.parse(q['page'] ?? '1') - 1) * parPage)
            .take(parPage)
            .toList(),
        totalPages: (tous.length / parPage).ceil(),
      );
    }
    final category = int.tryParse(
      q['categories[terms]'] ?? q['categories'] ?? '',
    );
    final source = category == null
        ? pages
        : [byCategory[category] ?? const []];
    final page = int.parse(q['page'] ?? '1');
    if (page > source.length) {
      return http.Response(
        '{"code":"rest_post_invalid_page_number","data":{"status":400}}',
        400,
      );
    }
    return _json(source[page - 1], totalPages: source.length);
  });
}

http.Response _json(Object body, {int? totalPages}) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  200,
  headers: {
    'content-type': 'application/json; charset=UTF-8',
    'x-wp-totalpages': '${totalPages ?? 1}',
  },
);

/// Simule le paquet home_widget (widget d'écran d'accueil) : [launchedFrom]
/// est le lien qui a ouvert l'app ; les appels sont notés dans [calls].
void mockHomeWidget({String? launchedFrom, List<MethodCall>? calls}) {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(const MethodChannel('home_widget'), (
    call,
  ) async {
    calls?.add(call);
    return switch (call.method) {
      'initiallyLaunchedFromHomeWidget' => launchedFrom,
      'updateWidget' => true,
      _ => null,
    };
  });
  messenger.setMockStreamHandler(
    const EventChannel('home_widget/updates'),
    MockStreamHandler.inline(onListen: (_, _) {}),
  );
}

/// Un téléphone sans son ni notifications, à l'heure voulue.
Telephone faux({
  DateTime? maintenant,
  DateTime Function()? horloge,
  Avertisseur avertisseur = const AvertisseurMuet(),
  LecteurFactice? lecteur,
  MoteurFactice? moteur,
  Lexique? lexique,
  http.Client? compteur,
}) => Telephone(
  dossierSon: () async => Directory.systemTemp,
  avertisseur: avertisseur,
  lecteur: () => lecteur ?? LecteurFactice(),
  moteur: (_) => moteur ?? MoteurFactice(),
  lexique: lexique,
  compteur: compteur,
  maintenant: horloge ?? () => maintenant ?? DateTime(2026, 10, 20, 12, 30),
);

/// Lance l'app au format d'un iPhone, accueil déjà passé.
Future<SharedPreferences> lancer(
  WidgetTester tester, {
  required http.Client client,
  Telephone? telephone,
  Map<String, Object> reglages = const {'accueil_fait': true},
  Size taille = const Size(390, 844),
}) async {
  tester.view.physicalSize = taille * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(reglages);
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    LebienheureuxApp(
      api: WpApi(client: client),
      prefs: prefs,
      telephone: telephone ?? faux(),
    ),
  );
  await tester.pumpAndSettle();
  return prefs;
}

/// Un article déjà mis en forme, pour les règles qui n'ont pas besoin du site.
Article article(
  int id, {
  String titre = 'Titre',
  String chapo = '',
  String contenu = '<p>Contenu.</p>',
  DateTime? date,
  DateTime? modifie,
  DateTime? uneFin,
  List<int> rubriques = const [1],
  List<int> etiquettes = const [],
}) => Article(
  id: id,
  title: titre,
  excerpt: chapo,
  contentHtml: contenu,
  link: 'https://lebienheureux.be/2026/12/article-$id/',
  date: date ?? DateTime(2026, 12, 24, 7),
  modified: modifie,
  uneFin: uneFin,
  categoryIds: rubriques,
  tagIds: etiquettes,
);

/// Un paragraphe de [minutes] de lecture, à 220 mots par minute.
String minutesDeTexte(double minutes) =>
    '<p>${List.filled((minutes * 220).round(), 'mot').join(' ')}.</p>';

/// Le lexique embarqué, lu sans passer par le téléphone.
Lexique lexiqueDuJournal() => Lexique([
  for (final j in jsonDecode(
    File('assets/donnees/lexique.json').readAsStringSync(),
  ) as List)
    Mot.fromJson((j as Map).cast<String, dynamic>()),
]);

/// Les vraies polices du journal : sans elles, un test ne voit pas un texte
/// qui déborde.
Future<void> chargerPolices() async {
  const familles = {
    'Baskervville': ['Regular'],
    'CrimsonText': ['Regular', 'Italic', 'SemiBold', 'Bold'],
    'OpenSans': ['Regular', 'SemiBold', 'Bold'],
    'Gelasio': ['Regular', 'Italic', 'SemiBold', 'Bold'],
    'ArchivoNarrow': ['Bold'],
  };
  for (final MapEntry(key: famille, value: styles) in familles.entries) {
    final police = FontLoader(famille);
    for (final s in styles) {
      police.addFont(
        Future.value(
          ByteData.sublistView(
            File('assets/fonts/$famille-$s.ttf').readAsBytesSync(),
          ),
        ),
      );
    }
    await police.load();
  }
}

/// Note ce que l'app demande au système de notifier.
class AvertisseurFactice extends AvertisseurMuet {
  AvertisseurFactice({this.accorde = true, this.enPanne = false});

  final bool accorde;

  /// Le système refuse de préparer les notifications.
  bool enPanne;
  var demandes = 0;
  final programmes = <Set<Avis>>[];

  @override
  Future<bool> demander() async {
    demandes++;
    if (enPanne) throw StateError('invalid_icon');
    return accorde;
  }

  @override
  Future<void> programmer(
    Reglages reglages,
    List<Echeance> aRappeler, {
    bool widgets = false,
  }) async => programmes.add({
    for (final a in Avis.values)
      if (reglages.avis(a)) a,
  });
}

/// Note ce qu'on lui demande de jouer ; [finir] fait avancer la file.
class LecteurFactice implements Lecteur {
  final joues = <String>[];

  /// Les sons de l'app encore à enregistrer, comme s'ils y étaient.
  final sons = <String>{};
  final _morceau = StreamController<int>.broadcast(sync: true);
  final _epuise = StreamController<void>.broadcast(sync: true);
  final _panne = StreamController<void>.broadcast(sync: true);
  final _enLecture = StreamController<bool>.broadcast(sync: true);
  var _index = 0;
  var joue = false;
  var vitesseDemandee = 1.0;

  void finir() {
    if (_index + 1 < joues.length) {
      _morceau.add(++_index);
    } else {
      _epuise.add(null);
    }
  }

  void tomberEnPanne() => _panne.add(null);
  void couper() => _enLecture.add(false);

  @override
  Future<void> preparer() async {}
  @override
  Future<void> charger(String chemin) async {
    _verifier(chemin);
    joues
      ..clear()
      ..add(chemin);
    _index = 0;
    position = Duration.zero;
  }

  @override
  Future<void> ajouter(String chemin) async {
    _verifier(chemin);
    joues.add(chemin);
  }

  /// Le vrai lecteur échoue sur un son qui n'est pas dans l'app.
  void _verifier(String chemin) {
    if (chemin.startsWith('assets/') &&
        !sons.contains(chemin) &&
        !File(chemin).existsSync()) {
      throw StateError('Son absent : $chemin');
    }
  }

  @override
  Future<void> allerA(int index, [Duration position = Duration.zero]) async {
    _index = index;
    this.position = position;
  }

  @override
  Duration position = Duration.zero;
  @override
  Future<void> jouer() async => joue = true;
  @override
  Future<void> pause() async => joue = false;
  @override
  Future<void> arreter() async => joue = false;
  @override
  Future<void> vitesse(double v) async => vitesseDemandee = v;
  @override
  Stream<int> get morceau => _morceau.stream;
  @override
  Stream<void> get epuise => _epuise.stream;
  @override
  Stream<void> get panne => _panne.stream;
  @override
  Stream<bool> get enLecture => _enLecture.stream;
  @override
  Future<void> dispose() async {}
}

/// Une voix qui « fabrique » des fichiers nommés d'après le texte.
class MoteurFactice implements MoteurVocal {
  MoteurFactice({this.disponible = true});

  final bool disponible;
  final dits = <String>[];

  @override
  String get nom => 'Voix de test';
  @override
  Future<bool> preparer() async => disponible;
  @override
  Future<String> dire(
    String texte, {
    required String dossier,
    required String nom,
  }) async {
    dits.add(texte);
    return '$dossier/$nom.wav';
  }

  @override
  Future<void> arreter() async {}
}

/// De la couverture au journal complet, par sa porte.
Future<void> ouvrirToutLeJournal(WidgetTester t) async {
  final porte = find.text('Tout le journal');
  if (find
      .byKey(const PageStorageKey('couverture'))
      .hitTestable()
      .evaluate()
      .isEmpty) {
    await t.tap(find.text('Journal').hitTestable().last);
    await t.pumpAndSettle();
  }
  await descendreLaCouverture(t, porte);
  await t.tap(porte);
  await t.pumpAndSettle();
}

/// La page qui défile, pas le bandeau des rubriques.
Finder laPage() => find
    .byWidgetPredicate(
      (w) => w is ScrollView && w.scrollDirection == Axis.vertical,
    )
    .last;

/// Son défilement, pour `scrollUntilVisible`.
Finder leDefilement() => find
    .byWidgetPredicate(
      (w) =>
          w is Scrollable &&
          axisDirectionToAxis(w.axisDirection) == Axis.vertical,
    )
    .last;

/// « 5 min » et les autres durées de la couverture, sous les titres du jour.
Future<void> choisirDuree(WidgetTester t, String duree) async {
  final choix = find.text(duree);
  await descendreLaCouverture(t, choix);
  await t.tap(choix);
  await t.pumpAndSettle();
}

/// Comme le pouce, sur le côté : au milieu, la poignée déplie les titres.
Future<void> descendreLaCouverture(WidgetTester t, Finder quoi) async {
  final page = find.byKey(const PageStorageKey('couverture'));
  final zone = t.getRect(page);
  for (var i = 0; i < 60 && quoi.hitTestable().evaluate().isEmpty; i++) {
    await t.dragFrom(
      Offset(zone.right - 12, zone.center.dy),
      const Offset(0, -120),
    );
    await t.pumpAndSettle();
  }
  expect(quoi.hitTestable(), findsOne);
}
