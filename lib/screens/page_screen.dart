import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/wp_page.dart';
import '../services/wp_api.dart';
import '../theme.dart';
import '../widgets/ecran.dart';
import '../widgets/article_html.dart';
import '../widgets/journal_bits.dart';
import '../widgets/mise_en_page.dart';

/// Page statique du site (« Le Bien Heureux ? », « À propos »…).
class PageScreen extends StatefulWidget {
  const PageScreen({super.key, required this.slug, required this.title});

  final String slug;
  final String title;

  @override
  State<PageScreen> createState() => _PageScreenState();
}

class _PageScreenState extends State<PageScreen> {
  late Future<WpPage> _page;

  @override
  void initState() {
    super.initState();
    _page = _load();
  }

  Future<WpPage> _load() => context.read<WpApi>().fetchPage(widget.slug);

  @override
  Widget build(BuildContext context) {
    final side = math.max(20.0, margeLaterale(context));
    return Scaffold(
      appBar: BarreDeTitre(titre: widget.title),
      body: Cadre(
        child: FutureBuilder<WpPage>(
          future: _page,
          builder: (context, snap) {
            if (snap.hasError) {
              return ListView(
                children: [
                  EnDeux(
                    debut: [
                      CapybaraMessage(
                        title: 'Pas de réseau dans la pièce ?',
                        text: '${snap.error}',
                        action: 'Réessayer',
                        onAction: () => setState(() => _page = _load()),
                      ),
                    ],
                  ),
                ],
              );
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final page = snap.data!;
            final titre = Text(page.title, style: context.typo.titreArticle);
            // Le journal ouvert : le titre à gauche, le texte à droite.
            if (deuxPages(context) case final pages?) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, 24, pages.blanc, 0),
                    child: SizedBox(width: pages.gauche, child: titre),
                  ),
                  Expanded(
                    child: CustomScrollView(
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(0, 24, 16, 48),
                          sliver: ArticleHtml(page.contentHtml, sliver: true),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }
            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(side, 24, side, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [titre, const Filet(margin: 16)],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(side, 8, side, 48),
                  sliver: ArticleHtml(page.contentHtml, sliver: true),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
