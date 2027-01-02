import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/compteur.dart';
import '../services/local_store.dart';
import '../services/wp_api.dart';
import '../state/feed_controller.dart';
import '../theme.dart';
import '../widgets/ecran.dart';
import '../widgets/feed_list.dart';
import '../widgets/journal_bits.dart';
import '../widgets/mise_en_page.dart';
import '../widgets/tiles.dart';

/// « Chercher dans le journal ».
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.depart});

  /// Recherche lancée d'emblée (« Les articles qui en parlent »).
  final String? depart;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final FeedController _feed;
  late final Compteur _compteur;
  late final _champ = TextEditingController(text: widget.depart);
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _compteur = context.read();
    _feed = FeedController(context.read<WpApi>(), context.read<LocalStore>());
    if (widget.depart case final mot?) _feed.search(mot);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    if (_feed.query.isNotEmpty && !_feed.loading && _feed.error == null) {
      _compteur.recherche(trouve: _feed.articles.isNotEmpty);
    }
    _champ.dispose();
    _feed.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 350),
      () => _feed.search(value),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _feed,
      child: Scaffold(
        appBar: BarreDeTitre(
          espace: 0,
          contenu: TextField(
            controller: _champ,
            autofocus: widget.depart == null,
            textInputAction: TextInputAction.search,
            style: context.typo.resume.copyWith(fontSize: 18),
            decoration: InputDecoration(
              hintText: 'Chercher dans le journal',
              hintStyle: context.typo.resume.copyWith(
                fontSize: 18,
                color: context.encres.encrePale,
              ),
              border: InputBorder.none,
            ),
            onChanged: _onChanged,
            onSubmitted: (v) {
              _debounce?.cancel();
              _feed.search(v);
            },
          ),
        ),
        body: Cadre(
          child: Consumer<FeedController>(
            builder: (context, feed, _) {
              if (feed.query.isEmpty) {
                return ListView(
                  children: const [
                    EnDeux(
                      debut: [
                        CapybaraMessage(
                          title: 'Que cherche-t-on ?',
                          text:
                              'Un sujet, une marque, un mot du titre… '
                              'Le capybara fouille les archives.',
                        ),
                      ],
                    ),
                  ],
                );
              }
              return FeedList(
                controller: feed,
                storageKey: 'search',
                enTete: false,
                emptyTitle: 'Rien trouvé pour « ${feed.query} »',
                emptyText:
                    'Le capybara a pourtant bien cherché. '
                    'Essayez un autre mot ?',
                rows: (context) {
                  final items = feed.articles;
                  return [
                    Ligne((_) => const SizedBox(height: 12)),
                    ...lignesDArticles(
                      context,
                      items,
                      (a) => TitreTile(article: a, list: items, resume: true),
                    ),
                  ];
                },
              );
            },
          ),
        ),
      ),
    );
  }
}
