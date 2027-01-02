import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// Bandeau des rubriques, sous l'en-tête et sans filet :
/// « À LA UNE  TOUT LE JOURNAL  ACTUALITÉS … »
class NavStrip extends StatefulWidget {
  const NavStrip({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelect,
  });

  /// (clé, libellé)
  final List<(String, String)> items;
  final String selected;
  final ValueChanged<String> onSelect;

  static const hauteur = 44.0;

  @override
  State<NavStrip> createState() => _NavStripState();
}

class _NavStripState extends State<NavStrip> {
  /// Le blanc autour d'un nom, compris dans sa zone de toucher.
  static const _ecart = 9.0;

  final _keys = <String, GlobalKey>{};

  @override
  void didUpdateWidget(NavStrip old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) {
      // Amène la rubrique choisie dans le champ, en douceur.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _keys[widget.selected]?.currentContext;
        if (ctx != null) {
          // Le bandeau seul : la page dessous ne bouge pas.
          Scrollable.of(ctx).position.ensureVisible(
            ctx.findRenderObject()!,
            alignment: 0.5,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: NavStrip.hauteur,
      color: context.encres.papier,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        // Le premier nom tombe sous la date de l'en-tête.
        padding: const EdgeInsets.symmetric(horizontal: 22 - _ecart),
        itemCount: widget.items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 2),
        itemBuilder: (context, i) {
          final (key, label) = widget.items[i];
          final active = key == widget.selected;
          return InkWell(
            key: _keys.putIfAbsent(key, GlobalKey.new),
            onTap: () {
              HapticFeedback.selectionClick();
              widget.onSelect(key);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: _ecart),
              child: Center(
                child: Semantics(
                  selected: active,
                  button: true,
                  child: Text(
                    label.toUpperCase(),
                    style: context.typo.nav.copyWith(
                      color: active
                          ? context.encres.rouge
                          : context.encres.encre,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
