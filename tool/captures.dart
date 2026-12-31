// Les captures des stores : l'app se promène seule dans ses écrans, avec le
// vrai journal, et annonce chacun par « CAPTURE:nom ». C'est tool/captures.sh
// qui prend la photo. À lancer dans un simulateur, jamais sur un téléphone :
// les réglages de l'app y sont remplacés.
import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lebienheureux/app.dart';
import 'package:lebienheureux/config.dart';
import 'package:lebienheureux/ecoute/ecoute_controller.dart';
import 'package:lebienheureux/ecoute/lecteur.dart';
import 'package:lebienheureux/screens/article_reader.dart';
import 'package:lebienheureux/screens/home_shell.dart';
import 'package:lebienheureux/screens/labo_screen.dart';
import 'package:lebienheureux/services/liens.dart';
import 'package:lebienheureux/services/wp_api.dart';
import 'package:lebienheureux/state/feed_controller.dart';
import 'package:lebienheureux/state/reglages.dart';
import 'package:lebienheureux/telephone.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// L'article montré ouvert : `--dart-define=ARTICLE=5877`.
const _article = int.fromEnvironment('ARTICLE');

/// Celui que l'app lit à voix haute ; à défaut, le même.
const _ecoute = int.fromEnvironment('ECOUTE');

/// Les articles à laisser de côté, séparés par des virgules. Une fiche de store
/// est une affiche : pas de visage, ni de photo de presse prêtée pour un article.
const _sans = String.fromEnvironment('SANS');

/// Un message inventé, sans marque : une fiche de store n'accuse personne.
const _sms =
    'Votre colis est bloqué à la douane. Payez 1,99 € avant ce soir, sinon il '
    'sera renvoyé : https://colis-livraison-be.top/payer';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await initializeDateFormatting('fr_FR');
  final prefs = await SharedPreferences.getInstance();
  await prefs.clear();
  await prefs.setBool('accueil_fait', true);
  await prefs.setStringList('appareils', ['iphone', 'mac', 'windows']);
  final t = await Telephone.ouvrir();
  final telephone = Telephone(
    dossier: t.dossier,
    dossierSon: t.dossierSon,
    avertisseur: t.avertisseur,
    lecteur: _LecteurMuet.new,
    moteur: t.moteur,
    lexique: t.lexique,
    prononciation: t.prononciation,
    liaisons: t.liaisons,
  );
  runApp(LebienheureuxApp(api: _Tri(), prefs: prefs, telephone: telephone));
  try {
    await _promenade();
  } on Object catch (e, pile) {
    debugPrint('CAPTURE-RATEE:$e\n$pile');
  }
  debugPrint('CAPTURE-FIN');
}

Future<void> _promenade() async {
  await _attendre(25);
  final accueil = _element((w) => w is HomeShell)!;
  final reglages = accueil.read<Reglages>();
  final articles = accueil.read<FeedController>().articles;
  final id = _article == 0 ? articles.first.id : _article;
  void retour() => Navigator.of(accueil).popUntil((r) => r.isFirst);

  await _photo('01-pause');

  _toucher('Le Journal');
  await _attendre(4);
  await _photo('02-journal');

  await ouvrirArticleParId(accueil, id, connus: [articles]);
  await _attendre(5);
  await _photo('03-article');

  if (_ecoute != 0) {
    retour();
    await _attendre(1);
    await ouvrirArticleParId(accueil, _ecoute, connus: [articles]);
    await _attendre(5);
  }
  final lu = _element((w) => w is ArticleView)!.widget as ArticleView;
  await accueil.read<EcouteController>().ecouter([lu.article]);
  await _attendre(5);
  await _photo('04-ecouter');
  await accueil.read<EcouteController>().arreter();
  retour();
  await _attendre(1);

  ouvrirLabo(accueil, OutilLabo.loupe, texte: _sms);
  await _attendre(25);
  await _photo('05-loupe');
  retour();
  await _attendre(1);

  for (final (nom, onglet) in [
    ('06-dossiers', 'Dossiers'),
    ('07-a-faire', 'À faire'),
    ('08-secours', 'Secours'),
  ]) {
    _toucher(onglet);
    await _attendre(5);
    await _photo(nom);
  }

  await reglages.setGrandConfort(true);
  await _attendre(2);
  _toucher('Écouter');
  await _attendre(3);
  await _photo('09-grand-confort');
}

Future<void> _attendre(int secondes) =>
    Future<void>.delayed(Duration(seconds: secondes));

/// Reste sur l'écran tant que la photo n'est pas prise : dans un simulateur
/// lent, elle peut demander dix secondes. captures.sh prévient par un fichier.
Future<void> _photo(String nom) async {
  final prise = File('${Directory.systemTemp.path}/photo-$nom');
  if (prise.existsSync()) prise.deleteSync();
  debugPrint('CAPTURE:$nom');
  for (var i = 0; i < 90 && !prise.existsSync(); i++) {
    await _attendre(1);
  }
}

/// Le dernier élément à l'écran qui convient : le plus récent est au-dessus.
Element? _element(bool Function(Widget) convient) {
  Element? trouve;
  void visiter(Element e) {
    if (convient(e.widget)) trouve = e;
    e.visitChildren(visiter);
  }

  WidgetsBinding.instance.rootElement!.visitChildren(visiter);
  return trouve;
}

void _toucher(String texte) {
  // Le bandeau des rubriques écrit en capitales.
  final cible =
      _element((w) => w is Text && w.data == texte) ??
      _element((w) => w is Text && w.data == texte.toUpperCase());
  if (cible == null) throw StateError('Rien à toucher : « $texte »');
  final boite = cible.renderObject! as RenderBox;
  final ou = boite.localToGlobal(boite.size.center(Offset.zero));
  for (final e in <PointerEvent>[
    PointerDownEvent(pointer: 1, position: ou),
    PointerUpEvent(pointer: 1, position: ou),
  ]) {
    GestureBinding.instance.handlePointerEvent(e);
  }
}

/// Le vrai journal, moins les articles de [_sans].
class _Tri extends WpApi {
  static final _ids = {for (final id in _sans.split(',')) int.tryParse(id)};

  @override
  Future<ArticlePage> fetchPosts({
    int page = 1,
    int perPage = AppConfig.perPage,
    int? categoryId,
    String? search,
    DateTime? jour,
    bool parModification = false,
  }) async {
    final recu = await super.fetchPosts(
      page: page,
      perPage: perPage,
      categoryId: categoryId,
      search: search,
      jour: jour,
      parModification: parModification,
    );
    return ArticlePage([
      for (final a in recu.items)
        if (!_ids.contains(a.id)) a,
    ], recu.totalPages);
  }
}

/// Il fait semblant de lire : personne n'a demandé à entendre le journal
/// pendant une séance photo.
class _LecteurMuet implements Lecteur {
  @override
  Future<void> preparer() async {}
  @override
  Future<void> charger(String chemin) async {}
  @override
  Future<void> ajouter(String chemin) async {}
  @override
  Future<void> allerA(int index, [Duration position = Duration.zero]) async {}
  @override
  Duration get position => Duration.zero;
  @override
  Future<void> jouer() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> arreter() async {}
  @override
  Future<void> vitesse(double v) async {}
  @override
  Stream<int> get morceau => const Stream.empty();
  @override
  Stream<void> get epuise => const Stream.empty();
  @override
  Stream<void> get panne => const Stream.empty();
  @override
  Stream<bool> get enLecture => const Stream.empty();
  @override
  Future<void> dispose() async {}
}
