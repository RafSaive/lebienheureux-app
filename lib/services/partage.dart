import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../config.dart';
import '../models/article.dart';
import 'compteur.dart';

/// L'adresse courte d'un article : `https://cest.lu/6701`.
String lienCourt(Article article) => '${AppConfig.siteCourt}/${article.id}';

/// La même, comme on l'écrit ou la dicte : « cest.lu/6701 ».
String adresseCourte(Article article) =>
    lienCourt(article).replaceFirst('https://', '');

/// Envoie l'article à quelqu'un, avec son adresse courte. Le nom du journal
/// reste dans le message, pour qu'on sache où mène le lien.
Future<void> envoyerArticle(BuildContext context, Article article) async {
  context.read<Compteur>().partage('article', article);
  final origine = context.findRenderObject() as RenderBox?;
  await SharePlus.instance.share(
    ShareParams(
      subject: article.title,
      text:
          'Lu sur ${AppConfig.appName}\u00a0: ${article.title}\n'
          '${lienCourt(article)}',
      sharePositionOrigin: origine == null
          ? null
          : origine.localToGlobal(Offset.zero) & origine.size,
    ),
  );
}
