import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../services/liens.dart';
import '../state/journal_controller.dart';
import '../state/memoire.dart';
import '../theme.dart';
import '../widgets/journal_bits.dart';
import '../widgets/manchette.dart';
import 'article_reader.dart' show tailleDuTexte;
import 'favorites_screen.dart';
import 'page_screen.dart';
import 'reglages_screen.dart';
import '../widgets/touche.dart';

/// Menu latéral : favoris, taille du texte, réglages, toutes les rubriques et les pages du
/// journal.
class JournalDrawer extends StatelessWidget {
  const JournalDrawer({super.key, required this.onRubrique, this.onAFaire});

  final ValueChanged<String> onRubrique;

  /// « À faire », quand il n'est pas dans les onglets du bas.
  final VoidCallback? onAFaire;

  @override
  Widget build(BuildContext context) {
    final journal = context.watch<JournalController>();

    void push(Widget screen) {
      Navigator.of(context)
        ..pop()
        ..push(MaterialPageRoute<void>(builder: (_) => screen));
    }

    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: Manchette(size: 24),
            ),
            const SizedBox(height: 8),
            Text(
              AppConfig.tagline,
              style: context.typo.chapo.copyWith(fontSize: 17),
            ),
            const SizedBox(height: 8),
            _Link(
              label: 'Mes favoris',
              icon: Icons.bookmark_border,
              onTap: () => push(const FavoritesScreen()),
            ),
            _Link(
              label: 'Taille du texte',
              icon: Icons.format_size,
              onTap: () {
                final navigateur = Navigator.of(context)..pop();
                tailleDuTexte(navigateur.context);
              },
            ),
            if (onAFaire case final ouvrir?)
              _Link(
                label: 'À faire',
                icon: Icons.check_box_outlined,
                onTap: () {
                  Navigator.of(context).pop();
                  ouvrir();
                },
              ),
            _Link(
              label: 'Réglages',
              icon: Icons.tune_rounded,
              onTap: () => push(const ReglagesScreen()),
            ),
            const Etiquette(label: 'Rubriques'),
            for (final c in journal.rubriques)
              _Link(
                label: c.name,
                onTap: () {
                  Navigator.of(context).pop();
                  onRubrique(c.slug);
                },
              ),
            const Etiquette(label: 'Le journal'),
            for (final (slug, title) in AppConfig.pages)
              _Link(
                label: title,
                onTap: () => push(PageScreen(slug: slug, title: title)),
              ),
            _Link(
              label: 'Contact',
              icon: Icons.north_east,
              onTap: () => ouvrirDehors(Uri.parse(AppConfig.contactUrl)),
            ),
            const SizedBox(height: 28),
            Text(
              'Fait en Belgique, à lire où vous voulez.\n'
              'Surtout là où vous pensez.',
              style: context.typo.credit,
            ),
            const _Rang(),
          ],
        ),
      ),
    );
  }
}

/// Le rang du lecteur, tout en bas, pour qui le cherche.
class _Rang extends StatelessWidget {
  const _Rang();

  @override
  Widget build(BuildContext context) {
    final memoire = context.watch<Memoire>();
    final jours = memoire.joursDeLecture;
    if (jours == 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Text(
        '${memoire.rang.nom}, $jours ${jours == 1 ? 'jour' : 'jours'} de '
        'lecture.',
        style: context.typo.credit,
      ),
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({required this.label, required this.onTap, this.icon});

  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Touche(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Expanded(child: Text(label.toUpperCase(), style: context.typo.nav)),
            Icon(
              icon ?? Icons.chevron_right,
              size: 18,
              color: context.encres.encrePale,
            ),
          ],
        ),
      ),
    );
  }
}
