import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/article.dart';
import '../state/memoire.dart';
import '../state/reglages.dart';
import '../theme.dart';
import 'coin_corne.dart';
import 'mise_en_page.dart';
import 'photo_locale.dart';
import 'touche.dart';

/// On ne rend un numéro au lecteur qu'en touchant l'aperçu. La bande
/// n'ouvre ni article ni connexion, même pour chercher une photo.
class Tranche extends StatefulWidget {
  const Tranche({super.key, required this.articles, required this.page});
  final List<Article> articles;
  final int page;

  @override
  State<Tranche> createState() => _TrancheState();
}

class _TrancheState extends State<Tranche> {
  late int _choix = widget.page;
  bool _liste = false;
  final _bande = ScrollController(keepScrollOffset: false);
  Timer? _defilement;
  double _pas = 0;
  bool _glisse = false;

  @override
  void dispose() {
    _defilement?.cancel();
    _bande.dispose();
    super.dispose();
  }

  void _choisir(int numero) {
    final i = numero.clamp(0, widget.articles.length - 1);
    if (_choix != i || _liste) {
      setState(() {
        _choix = i;
        _liste = false;
      });
    }
  }

  void _cadrer() {
    if (!mounted || !_bande.hasClients) return;
    final p = _bande.position;
    final x = (_choix + .5) * _pas - p.viewportDimension / 2;
    _bande.jumpTo(x.clamp(0.0, p.maxScrollExtent));
  }

  void _sonder(double x) {
    final p = _bande.position;
    _choisir(((x + p.pixels) / _pas).floor());
    // Au bord, le papier avance d'une case sous le doigt immobile.
    _defilement?.cancel();
    final sens = x < 20
        ? -1
        : x > p.viewportDimension - 20
        ? 1
        : 0;
    if (sens == 0) return;
    _defilement = Timer.periodic(const Duration(milliseconds: 180), (timer) {
      if (!_bande.hasClients || !_glisse) {
        timer.cancel();
        return;
      }
      final place = _bande.position;
      final suite = (place.pixels + sens * _pas).clamp(
        0.0,
        place.maxScrollExtent,
      );
      if (suite == place.pixels) {
        timer.cancel();
        return;
      }
      _bande.jumpTo(suite);
      _choisir(((x + suite) / _pas).floor());
    });
  }

  void _lever() {
    _defilement?.cancel();
    _glisse = false;
    _cadrer();
  }

  Widget _rail(BuildContext context, Set<int> lus, double minimum) {
    final e = context.encres;
    return LayoutBuilder(
      builder: (context, c) {
        final pas = math.max(minimum, c.maxWidth / widget.articles.length);
        if (pas != _pas || !_bande.hasClients) {
          _pas = pas;
          WidgetsBinding.instance.addPostFrameCallback((_) => _cadrer());
        }
        return GestureDetector(
          dragStartBehavior: DragStartBehavior.down,
          onHorizontalDragStart: (d) {
            _glisse = d.globalPosition.dx >= 24;
          },
          onHorizontalDragUpdate: (d) {
            if (_glisse) {
              _sonder(d.localPosition.dx);
            }
          },
          onHorizontalDragEnd: (_) => _lever(),
          onHorizontalDragCancel: _lever,
          child: SingleChildScrollView(
            key: const PageStorageKey('tranche'),
            controller: _bande,
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            child: Row(
              children: [
                for (final (i, a) in widget.articles.indexed)
                  Touche(
                    choisie: i == _choix,
                    etiquette:
                        'Page ${i + 1}${lus.contains(a.id) ? ', lue' : ''}',
                    onTap: () {
                      _choisir(i);
                      _cadrer();
                    },
                    child: Container(
                      alignment: Alignment.center,
                      width: pas,
                      height: 64,
                      color: i == _choix ? e.rouge : e.papierCreux,
                      child: Text(
                        '${i + 1}',
                        style: context.typo.titreCarte.copyWith(
                          fontSize: i == _choix ? 25 : 20,
                          color: i == _choix
                              ? e.papier
                              : lus.contains(a.id)
                              ? e.encrePale
                              : e.titre,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    final a = widget.articles[_choix];
    final lus = context.watch<Memoire>().ouverts;
    final confort = context.select<Reglages, bool>((r) => r.grandConfort);
    final grand =
        MediaQuery.textScalerOf(context).scale(10) > 14 ||
        context.select<Reglages, double>((r) => r.textScale) > 1.4;
    final url = a.thumbUrl ?? a.imageUrl;
    final n = widget.articles.length;
    final apercu = Touche(
      onTap: () => Navigator.pop(context, _choix),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 10, 22, 18),
        child: CoinCorne(
          id: a.id,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'PAGE ${_choix + 1} SUR $n${lus.contains(a.id) ? ' · LU' : ''}',
                      style: context.typo.rubrique,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      a.title,
                      style: context.typo.titreCarte.copyWith(
                        height: 1.08,
                        fontSize: 23,
                      ),
                    ),
                  ],
                ),
              ),
              if (!grand && url != null)
                Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: SizedBox(
                    width: 88,
                    child: PhotoLocale(
                      key: ValueKey(url),
                      url: url,
                      secours: a.imageUrl,
                      format: 1.3,
                      legende: a.imageAlt,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    final boutons = Wrap(
      alignment: WrapAlignment.center,
      children: [
        TextButton(
          onPressed: _choix == 0 ? null : () => _choisir(_choix - 1),
          child: const Text('Précédent'),
        ),
        TextButton(
          onPressed: () => setState(() => _liste = !_liste),
          child: Text(_liste ? 'Masquer la liste' : 'Liste'),
        ),
        TextButton(
          onPressed: _choix + 1 == n ? null : () => _choisir(_choix + 1),
          child: const Text('Suivant'),
        ),
      ],
    );
    final contenu = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 10, 10, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Feuilleter le numéro',
                  style: context.typo.titreCarte,
                ),
              ),
              IconButton(
                tooltip: 'Fermer',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        apercu,
        if (grand) boutons else _rail(context, lus, confort ? 56 : 44),
        if (_liste)
          for (final (i, titre) in widget.articles.indexed)
            ListTile(
              selected: i == _choix,
              title: Text('${i + 1}. ${titre.title}'),
              onTap: () => _choisir(i),
            ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 20),
          child: Text(
            'Touchez l’aperçu pour lire cette page.',
            style: context.typo.note,
          ),
        ),
      ],
    );
    return Material(
      color: e.papier,
      child: SafeArea(
        top: false,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: e.rouge, width: 2)),
          ),
          child: SingleChildScrollView(
            key: const PageStorageKey('apercu-tranche'),
            child: deuxPagesDeLarge(context)
                ? Align(
                    alignment: Alignment.centerRight,
                    child: FractionallySizedBox(
                      widthFactor: .46,
                      child: contenu,
                    ),
                  )
                : contenu,
          ),
        ),
      ),
    );
  }
}
