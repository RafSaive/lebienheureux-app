import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../services/compteur.dart';
import '../services/partage.dart';
import '../config.dart';
import '../models/article.dart';
import '../theme.dart';
import 'ecran.dart';
import 'manchette.dart';

/// « Partager une phrase » : la phrase choisie, sur papier du journal.
void partagerPhrase(BuildContext context, Article article, String selection) {
  final phrase = preparerPhrase(selection);
  if (phrase.isEmpty) return;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _FeuillePhrase(article: article, phrase: phrase),
  );
}

/// Au-delà, ce n'est plus une phrase mais un article en photo.
const _maxPhrase = 420;

/// Retire les blancs et les guillemets déjà là ; coupe une sélection trop
/// longue à la fin d'une phrase.
String preparerPhrase(String selection) {
  var t = selection.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (t.startsWith('«') && t.endsWith('»') && t.indexOf('»') == t.length - 1) {
    t = t.substring(1, t.length - 1).trim();
  }
  if (t.length <= _maxPhrase) return t;
  final debut = t.substring(0, _maxPhrase);
  final fin = debut.lastIndexOf(RegExp(r'[.!?…](?=\s|$)'));
  if (fin > 80) return debut.substring(0, fin + 1);
  return '${debut.substring(0, debut.lastIndexOf(' '))}…';
}

class _FeuillePhrase extends StatefulWidget {
  const _FeuillePhrase({required this.article, required this.phrase});

  final Article article;
  final String phrase;

  @override
  State<_FeuillePhrase> createState() => _FeuillePhraseState();
}

class _FeuillePhraseState extends State<_FeuillePhrase> {
  final _cle = GlobalKey();
  bool _story = false;
  bool _envoie = false;

  Future<void> _partager(BuildContext context) async {
    setState(() => _envoie = true);
    context.read<Compteur>().partage('phrase');
    try {
      final rendu =
          _cle.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final origine = context.findRenderObject() as RenderBox?;
      final image = await rendu.toImage(pixelRatio: 3);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(png!.buffer.asUint8List(), mimeType: 'image/png'),
          ],
          fileNameOverrides: ['le-bien-heureux.png'],
          text: lienCourt(widget.article),
          sharePositionOrigin: origine == null
              ? null
              : origine.localToGlobal(Offset.zero) & origine.size,
        ),
      );
    } finally {
      if (mounted) setState(() => _envoie = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const TitrePage('Partager une phrase'),
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: context.encres.filet),
            ),
            constraints: const BoxConstraints(maxHeight: 420),
            child: FittedBox(
              child: RepaintBoundary(
                key: _cle,
                child: CartePhrase(
                  article: widget.article,
                  phrase: widget.phrase,
                  story: _story,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            children: [
              Pastille(
                label: 'Pour un message',
                choisie: !_story,
                onTap: () => setState(() => _story = false),
              ),
              Pastille(
                label: 'Pour une story',
                choisie: _story,
                onTap: () => setState(() => _story = true),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Builder(
            builder: (context) => FilledButton.icon(
              onPressed: _envoie ? null : () => _partager(context),
              icon: const Icon(Icons.ios_share),
              label: const Text('Partager la carte'),
            ),
          ),
        ],
      ),
    ),
  );
}

/// La carte elle-même : toujours sur papier de jour, quels que soient les
/// réglages de lecture.
class CartePhrase extends StatelessWidget {
  const CartePhrase({
    super.key,
    required this.article,
    required this.phrase,
    this.story = false,
  });

  final Article article;
  final String phrase;
  final bool story;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
    child: Theme(
      data: buildTheme(Encres.jour(age: 0.35)),
      child: Builder(builder: _carte),
    ),
  );

  Widget _carte(BuildContext context) {
    final typo = context.typo;
    final e = context.encres;
    final corps = switch (phrase.length) {
      < 90 => 31.0,
      < 180 => 26.0,
      < 300 => 22.0,
      _ => 19.0,
    };
    return Container(
      width: 360,
      height: story ? 640 : null,
      constraints: story ? null : const BoxConstraints(minHeight: 360),
      color: e.papier,
      padding: EdgeInsets.fromLTRB(28, story ? 64 : 26, 28, story ? 64 : 24),
      child: Column(
        mainAxisSize: story ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: Manchette(size: 25)),
          const SizedBox(height: 12),
          Divider(color: e.titre),
          if (story) const Spacer(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 26),
            child: Text(
              '« $phrase »',
              style: typo.titreCarte.copyWith(fontSize: corps, height: 1.22),
            ),
          ),
          if (story) const Spacer(),
          const DoubleFilet(),
          const SizedBox(height: 12),
          Text(
            article.title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: typo.resume.copyWith(fontSize: 14),
          ),
          const SizedBox(height: 4),
          Text(Uri.parse(AppConfig.siteUrl).host, style: typo.signe),
        ],
      ),
    );
  }
}
