import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../models/article.dart';
import '../models/feuille.dart';
import '../screens/article_reader.dart';
import '../screens/dossier_screen.dart';
import '../screens/page_screen.dart';
import '../state/dossiers_controller.dart';
import '../state/feed_controller.dart';
import '../state/journal_controller.dart';
import '../widgets/mot_explique.dart';
import '../widgets/tiles.dart';
import 'wp_api.dart';

/// Ouvre un lien touché dans l'app : un mot du lexique, un article ou un
/// dossier du journal restent ici, tout le reste part dans un navigateur
/// intégré. Une adresse apportée par le lecteur ([deLui]) part dans son vrai
/// navigateur : le nom du site y reste bien en vue, et l'app n'ouvre chez elle
/// que les liens choisis par la rédaction.
Future<bool> ouvrirLien(
  BuildContext context,
  String url, {
  bool deLui = false,
}) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return false;
  if (uri.scheme == 'mot') {
    montrerMot(context, Uri.decodeComponent(uri.path));
    return true;
  }
  final cible = CibleInterne.lire(uri);
  // Un article qui renvoie à lui-même montre ce que l'app ne sait pas faire,
  // comme un sondage : c'est la page du site qu'il faut ouvrir.
  final ouvert = context.findAncestorWidgetOfExactType<ArticleView>()?.article;
  if (cible?.article != null &&
      cible?.article ==
          CibleInterne.lire(Uri.parse(ouvert?.link ?? ''))?.article) {
    return ouvrirDehors(uri);
  }
  if (cible?.numero != null && cible?.numero == ouvert?.id) {
    return ouvrirDehors(uri);
  }
  if (cible != null && await _ouvrirDansLApp(context, cible)) return true;
  return ouvrirDehors(uri, dansLApp: !deLui);
}

Future<bool> ouvrirDehors(Uri uri, {bool dansLApp = true}) {
  final web = uri.scheme == 'http' || uri.scheme == 'https';
  return launchUrl(
    uri,
    mode: web && dansLApp
        ? LaunchMode.inAppBrowserView
        : LaunchMode.externalApplication,
  );
}

/// Ce que désigne une adresse de lebienheureux.be ou de cest.lu. Les adresses en `?p=123` ne
/// sont pas reconnues, exprès : la rédaction s'en sert pour envoyer le lecteur
/// sur la page du site.
class CibleInterne {
  const CibleInterne._({this.article, this.numero, this.dossier, this.page});

  /// Fin de l'adresse d'un article (`/2026/12/mon-article/` → `mon-article`).
  final String? article;

  /// Numéro d'un article, dans une adresse courte (`cest.lu/6701`).
  final int? numero;
  final String? dossier;
  final String? page;

  static CibleInterne? lire(Uri uri) {
    final hote = uri.host.replaceFirst(RegExp(r'^www\.'), '');
    final s = uri.pathSegments.where((p) => p.isNotEmpty).toList();
    if (hote == Uri.parse(AppConfig.siteCourt).host) {
      return s.length == 1 && RegExp(r'^\d{1,9}$').hasMatch(s[0])
          ? CibleInterne._(numero: int.parse(s[0]))
          : null;
    }
    if (hote != Uri.parse(AppConfig.siteUrl).host) return null;
    if (s.length == 3 &&
        RegExp(r'^\d{4}$').hasMatch(s[0]) &&
        RegExp(r'^\d{2}$').hasMatch(s[1])) {
      return CibleInterne._(article: s[2]);
    }
    if (s.length == 3 && s[0] == 'category' && s[1] == 'dossiers') {
      return CibleInterne._(dossier: s[2]);
    }
    if (s.length == 1 && AppConfig.pages.any((p) => p.$1 == s[0])) {
      return CibleInterne._(page: s[0]);
    }
    return null;
  }
}

Future<bool> _ouvrirDansLApp(BuildContext context, CibleInterne cible) async {
  if (cible.dossier case final slug?) {
    final id = context.read<JournalController>().bySlug(slug)?.id;
    final dossier = id == null
        ? null
        : context.read<DossiersController>().parId(id);
    if (dossier == null) return false;
    ouvrirDossier(context, dossier.id);
    return true;
  }
  if (cible.page case final slug?) {
    final titre = AppConfig.pages.firstWhere((p) => p.$1 == slug).$2;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PageScreen(slug: slug, title: titre),
      ),
    );
    return true;
  }
  final api = context.read<WpApi>();
  try {
    final Article? a;
    if (cible.numero case final numero?) {
      // Déjà sur le téléphone, il s'ouvre sans rien demander au site.
      a =
          context
              .read<FeedController>()
              .articles
              .where((a) => a.id == numero && !a.sansTexte)
              .firstOrNull ??
          await api.fetchPost(numero);
    } else {
      a = await api.fetchBySlug(cible.article!);
    }
    if (a == null || !context.mounted) return false;
    openArticle(context, [a], a, feuille: Feuille.lien);
    return true;
  } on ApiException {
    return false;
  }
}

/// Ouvre un article dont on ne connaît que le numéro (widget, notification,
/// échéance), en le cherchant d'abord dans [connus].
Future<void> ouvrirArticleParId(
  BuildContext context,
  int id, {
  List<List<Article>> connus = const [],
}) async {
  for (final liste in connus) {
    for (final a in liste) {
      if (a.id == id && !a.sansTexte) {
        return openArticle(context, [a], a, feuille: Feuille.lien);
      }
    }
  }
  final messager = ScaffoldMessenger.of(context);
  try {
    final a = await context.read<WpApi>().fetchPost(id);
    if (context.mounted) {
      openArticle(context, [a], a, feuille: Feuille.lien);
    }
  } on ApiException catch (e) {
    messager.showSnackBar(SnackBar(content: Text(e.message)));
  }
}
