import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../models/article.dart';
import '../services/liens.dart';
import '../state/horloge.dart';
import '../state/memoire.dart';
import '../state/pause_controller.dart';
import '../theme.dart';
import '../util/attentions.dart';
import '../widgets/courrier_capybara.dart';
import '../widgets/ecran.dart';
import '../widgets/journal_bits.dart';
import '../widgets/mise_en_page.dart';
import 'couverture.dart';
import 'home_shell.dart';

/// Une sortie choisie. L'heure et les lectures restent sur cet appareil.
class LaDer extends StatefulWidget {
  const LaDer({super.key, required this.numero, required this.lien});
  final List<Article> numero;
  final String lien;

  @override
  State<LaDer> createState() => _LaDerState();
}

class _LaDerState extends State<LaDer> {
  int _touches = 0;
  String? _confidence;

  void _refermer() {
    context.read<RetourAuJournal>().refermer();
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final pause = context.watch<PauseController>();
    final horloge = context.watch<Horloge>();
    final (titre, texte) = Attentions.fin(pause, horloge);
    final lus = context.watch<Memoire>().ouverts;
    final autres = widget.numero.where((a) => !lus.contains(a.id)).toList();
    final e = context.encres;
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: 0,
        title: Text(
          'La der',
          style: context.typo.bouton.copyWith(color: e.titre),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(color: e.filet),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Cadre(
          child: Builder(
            builder: (c) => DoublePage(
              nom: 'der',
              haut: 28,
              marge: deuxPages(c) != null
                  ? 20
                  : margeLaterale(c).clamp(22, double.infinity),
              debut: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Capybara(
                    taille: 94,
                    dort: horloge.capybaraDort,
                    onTap: () => setState(
                      () => _confidence = Attentions.confidence(
                        horloge.maintenant,
                        _touches++,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  titre,
                  style: context.typo.titreUne.copyWith(
                    fontSize: 33,
                    height: 1.04,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _confidence ?? texte,
                  style: context.typo.resume.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 22),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: e.rouge,
                    side: BorderSide(color: e.rouge),
                  ),
                  onPressed: _refermer,
                  child: const Text('Refermer le journal'),
                ),
                const SizedBox(height: 34),
              ],
              suite: [
                Text(
                  'S’IL VOUS RESTE UN PEU DE TEMPS',
                  style: context.typo.rubrique,
                ),
                const SizedBox(height: 10),
                if (autres.isNotEmpty) ...[
                  LigneLien(
                    titre: autres.length == 1
                        ? 'Le dernier titre à lire'
                        : 'Les ${autres.length} autres titres à lire',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => Ecran(
                          titre: 'À lire',
                          enfants: [
                            for (final a in autres)
                              LigneTitre(article: a, articles: autres),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const Filet(margin: 0),
                ],
                LigneLien(
                  titre: 'Le Réveil du Bien Heureux',
                  texte: 'La newsletter gratuite, chaque matin à 7 h',
                  onTap: () => ouvrirDehors(
                    Uri.parse('${widget.lien}${AppConfig.newsletterAnchor}'),
                  ),
                ),
                const Filet(margin: 0),
                LigneLien(
                  titre: 'Écrire au capybara',
                  texte: 'Une question, une erreur, une idée',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const Ecran(
                        titre: 'Écrire au capybara',
                        enfants: [CourrierDuCapybara()],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
