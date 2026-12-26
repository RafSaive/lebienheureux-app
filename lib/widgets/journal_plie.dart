import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/article.dart';
import '../theme.dart';
import '../util/dates.dart';
import 'ecran.dart';
import 'journal_bits.dart';
import 'manchette.dart';
import 'touche.dart';

/// Le journal du jour, plié, posé à côté de la pause : sa manchette, trois
/// photos, et l'envie de l'ouvrir.
class JournalPlie extends StatelessWidget {
  const JournalPlie({
    super.key,
    required this.articles,
    required this.reste,
    required this.jour,
    required this.onTap,
  });

  /// Où prendre les photos : les premiers articles qui en ont une.
  final List<Article> articles;

  /// Combien d'articles du jour ne sont pas dans la pause.
  final int reste;
  final DateTime jour;
  final VoidCallback onTap;

  String get _texte => switch (reste) {
    0 => 'La une complète, puis tous les jours précédents.',
    1 =>
      'Un autre article est paru aujourd’hui. Ensuite, tous les jours '
          'précédents.',
    _ =>
      '$reste autres articles sont parus aujourd’hui. Ensuite, tous les jours '
          'précédents.',
  };

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    final typo = context.typo;
    final illustres = articles.where((a) => a.imageUrl != null).take(3);
    final photos = [
      for (final (i, a) in illustres.indexed)
        i == 0 ? a.imageUrl! : a.thumbUrl ?? a.imageUrl!,
    ];
    return Stack(
      children: [
        // Les autres pages dépassent un peu.
        const Positioned.fill(child: _Feuille(angle: 0.014)),
        const Positioned.fill(child: _Feuille(angle: -0.009)),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Material(
            color: e.papier,
            elevation: 2,
            shadowColor: Colors.black54,
            surfaceTintColor: Colors.transparent,
            shape: Border.all(color: e.filetMoyen),
            child: Touche(
              onTap: onTap,
              etiquette: 'Ouvrir tout le journal. $_texte',
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: Manchette(size: 28, logo: false)),
                    const SizedBox(height: 7),
                    Text(
                      '${kickerDate(jour)}  •  '
                      'N° ${chiffresRomains(numeroDuJour(jour))}',
                      textAlign: TextAlign.center,
                      style: typo.credit,
                    ),
                    const SizedBox(height: 9),
                    const DoubleFilet(),
                    if (photos.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _Mosaique(photos),
                    ],
                    const SizedBox(height: 14),
                    Text('Tout le journal', style: typo.titreUne),
                    const SizedBox(height: 4),
                    Text(_texte, style: typo.resume.copyWith(fontSize: 16)),
                    const SizedBox(height: 12),
                    Text(
                      'Ouvrir le journal ›',
                      style: typo.bouton.copyWith(color: e.rouge),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Une page du journal, un peu de travers, sous la première.
class _Feuille extends StatelessWidget {
  const _Feuille({required this.angle});

  final double angle;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: angle,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: context.encres.papierCreux,
        border: Border.all(color: context.encres.filetMoyen),
      ),
    ),
  );
}

/// Une grande photo et deux petites, au même format : elles tombent juste.
class _Mosaique extends StatelessWidget {
  const _Mosaique(this.photos);

  final List<String> photos;

  static const _ecart = 6.0;

  @override
  Widget build(BuildContext context) {
    if (photos.length < 3) return ArticleImage(url: photos.first);
    return LayoutBuilder(
      builder: (context, c) {
        // Trois images au format 3:2 : la grande fait exactement la hauteur des
        // deux petites et de leur écart.
        final petite = math.max(0.0, (c.maxWidth - 2.5 * _ecart) / 3);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 2 * petite + 1.5 * _ecart,
              child: ArticleImage(url: photos[0]),
            ),
            const SizedBox(width: _ecart),
            SizedBox(
              width: petite,
              child: Column(
                children: [
                  ArticleImage(url: photos[1]),
                  const SizedBox(height: _ecart),
                  ArticleImage(url: photos[2]),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
