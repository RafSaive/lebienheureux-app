import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../ecoute/ecoute_controller.dart';
import '../models/article.dart';
import '../models/feuille.dart';
import '../services/wp_api.dart';
import '../state/horloge.dart';
import '../util/dates.dart';
import '../widgets/ecran.dart';
import '../widgets/en_tete.dart';
import '../widgets/journal_bits.dart';
import '../widgets/mise_en_page.dart';
import '../widgets/tiles.dart';

void ouvrirNumero(BuildContext context, DateTime jour) => Navigator.of(context)
    .push(MaterialPageRoute<void>(builder: (_) => NumeroScreen(jour: jour)));

/// La collection : un numéro par jour, du plus récent au premier.
class CollectionScreen extends StatelessWidget {
  const CollectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final aujourdhui = DateUtilsJour.jour(context.read<Horloge>().maintenant);
    final nombre = DateUtilsJour.ecart(premierJour, aujourdhui);
    DateTime jour(int i) =>
        DateTime(aujourdhui.year, aujourdhui.month, aujourdhui.day - 1 - i);

    return Ecran(
      titre: 'La collection',
      onglet: 'journal',
      actions: [
        IconButton(
          tooltip: 'Choisir une date',
          icon: const Icon(Icons.calendar_month_outlined),
          onPressed: () async {
            final choix = await showDatePicker(
              context: context,
              firstDate: premierJour,
              lastDate: aujourdhui,
              initialDate: jour(0),
              helpText: 'Le journal du…',
            );
            if (choix != null && context.mounted) ouvrirNumero(context, choix);
          },
        ),
      ],
      corps: Builder(
        builder: (context) {
          final marge = margeDEnTete(context);
          return ListView.builder(
            padding: EdgeInsets.fromLTRB(marge, 0, marge, 40),
            itemCount: nombre,
            itemBuilder: (context, i) {
              final d = jour(i);
              final nouveauMois = i == 0 || jour(i - 1).month != d.month;
              final mois = DateFormat('MMMM y', 'fr_FR').format(d);
              final semaine = DateFormat('EEEE d', 'fr_FR').format(d);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (i == 0)
                    const EnDeux(debut: [EnTete(), TitrePage('La collection')]),
                  if (nouveauMois) Etiquette(label: mois),
                  LigneLien(
                    titre:
                        '${semaine[0].toUpperCase()}${semaine.substring(1)}'
                        '${d.day == 1 ? 'er' : ''}',
                    texte: 'Numéro ${chiffresRomains(numeroDuJour(d))}',
                    onTap: () => ouvrirNumero(context, d),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// « Le journal du 23 décembre », tel qu'il est paru, corrections comprises.
class NumeroScreen extends StatefulWidget {
  const NumeroScreen({super.key, required this.jour});

  final DateTime jour;

  @override
  State<NumeroScreen> createState() => _NumeroScreenState();
}

class _NumeroScreenState extends State<NumeroScreen> {
  late DateTime _jour = widget.jour;
  late Future<List<Article>> _articles = _charger();

  Future<List<Article>> _charger() async =>
      (await context.read<WpApi>().fetchPosts(jour: _jour, perPage: 50)).items;

  void _aller(int jours) => setState(() {
    _jour = DateTime(_jour.year, _jour.month, _jour.day + jours);
    _articles = _charger();
  });

  @override
  Widget build(BuildContext context) {
    final hier = DateUtilsJour.jour(context.read<Horloge>().maintenant);
    return Ecran(
      titre: 'Numéro ${chiffresRomains(numeroDuJour(_jour))}',
      onglet: 'journal',
      actions: [
        IconButton(
          tooltip: 'La veille',
          icon: const Icon(Icons.chevron_left),
          onPressed: _jour.isAfter(premierJour) ? () => _aller(-1) : null,
        ),
        IconButton(
          tooltip: 'Le lendemain',
          icon: const Icon(Icons.chevron_right),
          onPressed: _jour.isBefore(hier) ? () => _aller(1) : null,
        ),
      ],
      corps: FutureBuilder<List<Article>>(
        future: _articles,
        builder: (context, snap) {
          final attente = snap.connectionState != ConnectionState.done;
          final items = snap.data ?? const <Article>[];
          return DoublePage(
            nom: 'numero-$_jour',
            enTete: true,
            jour: _jour,
            haut: 8,
            bas: 40,
            debut: [
              TitrePage(
                'Le journal du ${jourMois(_jour)}',
                note: attente || snap.hasError || items.isEmpty
                    ? dateLongue(_jour)
                    : '${dateLongue(_jour)}, ${items.length} '
                          '${items.length == 1 ? 'article' : 'articles'}. Le '
                          'texte est celui d’aujourd’hui : les corrections '
                          'parues depuis y sont, datées.',
              ),
              if (attente)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (snap.hasError)
                CapybaraMessage(
                  title: 'Pas de réseau dans la pièce ?',
                  text: '${snap.error}',
                  action: 'Réessayer',
                  onAction: () => _aller(0),
                )
              else if (items.isEmpty)
                const CapybaraMessage(
                  title: 'Rien n’est paru ce jour-là',
                  text: 'Le capybara avait pris sa journée.',
                )
              else
                UneTile(
                  feuille: Feuille.numero,
                  article: items.first,
                  list: items,
                ),
            ],
            suite: [
              if (items.isNotEmpty) ...[
                for (final (i, a) in items.skip(1).indexed) ...[
                  if (i > 0 || deuxPages(context) == null) const Filet(),
                  TitreTile(feuille: Feuille.numero, article: a, list: items),
                ],
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  onPressed: () =>
                      context.read<EcouteController>().ecouter(items),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Écouter ce numéro'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
