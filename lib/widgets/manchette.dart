import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../config.dart';
import '../state/retour_au_journal.dart';
import '../theme.dart';
import '../util/dates.dart';
import 'touche.dart';

/// Le titre du journal : capybara, « Le Bien Heureux » en rouge et le tampon
/// « .be » noir et jaune, posé de travers comme sur le site.
class Manchette extends StatelessWidget {
  const Manchette({super.key, this.size = 30, this.logo = true});

  final double size;
  final bool logo;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: AppConfig.appName,
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (logo) ...[
              Image.asset(
                'assets/brand/capybara.png',
                width: size * 1.05,
                height: size * 1.05,
                filterQuality: FilterQuality.medium,
              ),
              SizedBox(width: size * 0.12),
            ],
            Text(
              AppConfig.appName,
              maxLines: 1,
              style: TextStyle(
                fontFamily: Fonts.manchette,
                fontSize: size,
                height: 1,
                letterSpacing: -0.02 * size,
                color: context.encres.rouge,
              ),
            ),
            Padding(
              padding: EdgeInsets.only(left: size * 0.12, bottom: size * 0.02),
              child: _Tampon(size: size * 0.36),
            ),
          ],
        ),
      ),
    );
  }
}

/// La manchette des pages intérieures : on la touche pour revenir à la une.
class ManchetteRetour extends StatelessWidget {
  const ManchetteRetour({super.key, this.size = 22, this.logo = true});

  final double size;
  final bool logo;

  @override
  Widget build(BuildContext context) => Touche(
    etiquette: '${AppConfig.appName}, revenir à la une',
    onTap: () => revenirALaUne(context),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Manchette(size: size, logo: logo),
      ),
    ),
  );
}

/// Le titre courant d'un article : le nom du journal et le jour, sur une ligne
/// fine, comme en haut des pages intérieures. Il part avec le défilement.
class TitreCourant extends StatelessWidget {
  const TitreCourant(this.date, {super.key});
  final DateTime date;

  @override
  Widget build(BuildContext context) => Touche(
    etiquette:
        '${AppConfig.appName}, ${kickerDate(date).toLowerCase()}, '
        'revenir à la une',
    onTap: () => revenirALaUne(context),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Flexible(flex: 3, child: Manchette(size: 17)),
          const SizedBox(width: 12),
          Flexible(
            flex: 2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                kickerDate(date),
                style: context.typo.rubrique.copyWith(
                  fontSize: 11.5,
                  color: context.encres.encrePale,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Tampon extends StatelessWidget {
  const _Tampon({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: 20 * math.pi / 180,
      alignment: Alignment.bottomLeft,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          size * 0.5,
          size * 0.3,
          size * 0.45,
          size * 0.28,
        ),
        decoration: BoxDecoration(
          // Le tampon reste noir et jaune, même la nuit.
          color: Colors.black,
          borderRadius: BorderRadius.circular(size * 0.12),
        ),
        foregroundDecoration: BoxDecoration(
          border: Border.all(
            color: context.encres.jaune.withValues(alpha: 0.8),
            width: 0.8,
          ),
          borderRadius: BorderRadius.circular(size * 0.08),
        ),
        margin: EdgeInsets.zero,
        child: Text(
          '.be',
          style: TextStyle(
            fontFamily: Fonts.tampon,
            fontWeight: FontWeight.w700,
            fontSize: size,
            height: 1,
            letterSpacing: 0.1 * size,
            color: context.encres.jaune,
          ),
        ),
      ),
    );
  }
}

/// Barre du haut : menu, manchette, recherche — fine ligne grise dessous.
class JournalTopBar extends StatelessWidget implements PreferredSizeWidget {
  const JournalTopBar({
    super.key,
    required this.onMenu,
    required this.onSearch,
  });

  final VoidCallback onMenu;
  final VoidCallback onSearch;

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.encres.papier,
      child: SafeArea(
        bottom: false,
        child: Container(
          height: preferredSize.height,
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: context.encres.filet)),
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Menu',
                icon: const Icon(Icons.menu_rounded, size: 28),
                onPressed: onMenu,
              ),
              const Expanded(child: Center(child: ManchetteRetour(size: 26))),
              IconButton(
                tooltip: 'Chercher dans le journal',
                icon: const Icon(Icons.search_rounded, size: 28),
                onPressed: onSearch,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
