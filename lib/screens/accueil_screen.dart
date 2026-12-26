import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../state/reglages.dart';
import '../theme.dart';
import '../widgets/choix_avis.dart';
import '../widgets/choix_compteur.dart';
import '../widgets/choix_nuit.dart';
import '../widgets/ecran.dart';
import '../widgets/manchette.dart';
import '../widgets/mise_en_page.dart';
import '../widgets/notification_polie.dart';
import 'a_faire_view.dart';
import 'secours_view.dart';

/// Le premier lancement : quelle taille, quel papier le soir, quels appareils,
/// quelles notifications, et la notification polie. Chaque étape peut se passer, tout se change plus
/// tard dans les réglages.
class AccueilScreen extends StatefulWidget {
  const AccueilScreen({super.key, this.onFini});

  /// Quand on la revoit depuis les réglages. Au premier lancement, le journal
  /// prend sa place tout seul.
  final VoidCallback? onFini;

  @override
  State<AccueilScreen> createState() => _AccueilScreenState();
}

class _AccueilScreenState extends State<AccueilScreen> {
  final _defilement = ScrollController();
  int _etape = 0;

  @override
  void dispose() {
    _defilement.dispose();
    super.dispose();
  }

  void _aller(int etape) {
    FocusScope.of(context).unfocus();
    setState(() => _etape = etape);
    if (_defilement.hasClients) _defilement.jumpTo(0);
  }

  Future<void> _finir() async {
    await context.read<Reglages>().setAccueilFait(true);
    widget.onFini?.call();
  }

  @override
  Widget build(BuildContext context) {
    final confort = context.watch<Reglages>().grandConfort;
    final etapes = <Widget>[
      _Presentation(onChoix: () => _aller(1)),
      // Le grand confort s'installe souvent pour quelqu'un d'autre : autant
      // laisser son numéro tout de suite.
      if (confort) const FormulaireProche(),
      const _Nuit(),
      const _Appareils(),
      const _Avis(),
      const NotificationPolie(),
    ];
    final etape = _etape.clamp(0, etapes.length - 1);

    return PopScope(
      canPop: etape == 0,
      onPopInvokedWithResult: (parti, _) {
        if (!parti) _aller(etape - 1);
      },
      child: Scaffold(
        body: Cadre(
          child: SafeArea(
            left: false,
            right: false,
            child: Builder(
              builder: (context) =>
                  _feuille(context, etapes[etape], etape, etapes.length - 1),
            ),
          ),
        ),
      ),
    );
  }

  Widget _feuille(BuildContext context, Widget contenu, int etape, int fin) {
    final pages = deuxPages(context);
    final marge = pages == null ? margeLaterale(context) + 4 : 16.0;
    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: _defilement,
            key: ValueKey(etape),
            padding: EdgeInsets.fromLTRB(marge, 24, marge, 24),
            children: [contenu],
          ),
        ),
        if (etape > 0)
          Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: context.encres.filet)),
            ),
            // Le journal ouvert : les boutons sous la page de droite.
            padding: EdgeInsets.fromLTRB(
              pages == null ? marge : marge + pages.gauche + pages.blanc,
              12,
              marge,
              12,
            ),
            // En très grands caractères, les boutons s'empilent.
            child: OverflowBar(
              alignment: MainAxisAlignment.spaceBetween,
              overflowAlignment: OverflowBarAlignment.center,
              overflowSpacing: 4,
              children: [
                TextButton(
                  onPressed: () => _aller(etape - 1),
                  child: const Text('Retour'),
                ),
                Text('$etape sur $fin', style: context.typo.credit),
                FilledButton(
                  onPressed: etape == fin ? _finir : () => _aller(etape + 1),
                  child: Text(etape == fin ? 'Ouvrir le journal' : 'Suite'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Première question : taille classique ou grand confort visuel ? Le texte
/// change de taille sous les yeux dès qu'on choisit.
class _Presentation extends StatelessWidget {
  const _Presentation({required this.onChoix});

  final VoidCallback onChoix;

  @override
  Widget build(BuildContext context) {
    final reglages = context.watch<Reglages>();
    final typo = context.typo;
    return EnDeux(
      debut: [
        const SizedBox(height: 12),
        const Center(child: Manchette(size: 38)),
        const SizedBox(height: 14),
        Text(
          AppConfig.tagline,
          textAlign: TextAlign.center,
          style: typo.chapo.copyWith(fontSize: 20),
        ),
        const SizedBox(height: 18),
        const DoubleFilet(),
        const SizedBox(height: 18),
        Text(
          'Un journal qui tient dans une pause, et qui se termine. Pas de '
          'compte, pas de publicité, et le journal ne sait pas qui vous êtes.',
          style: typo.resume.copyWith(fontSize: 17),
        ),
        const SizedBox(height: 8),
        const ChoixCompteur(),
        const SizedBox(height: 18),
      ],
      suite: [
        Text('Comment voulez-vous le lire ?', style: typo.titreUne),
        const SizedBox(height: 14),
        _Choix(
          titre: 'Taille classique du journal',
          texte: 'Le texte à sa taille habituelle, avec tous les onglets.',
          onTap: () async {
            await reglages.setGrandConfort(false);
            onChoix();
          },
        ),
        const SizedBox(height: 12),
        _Choix(
          titre: 'Grand confort visuel',
          texte: 'Grands caractères, gros boutons, l’écoute en premier.',
          grand: true,
          onTap: () async {
            await reglages.setGrandConfort(true);
            onChoix();
          },
        ),
        const SizedBox(height: 16),
        Text(
          'Vous pourrez changer d’avis dans les réglages.',
          textAlign: TextAlign.center,
          style: typo.note,
        ),
      ],
    );
  }
}

class _Choix extends StatelessWidget {
  const _Choix({
    required this.titre,
    required this.texte,
    required this.onTap,
    this.grand = false,
  });

  final String titre;
  final String texte;
  final bool grand;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    style: OutlinedButton.styleFrom(
      padding: const EdgeInsets.all(18),
      alignment: Alignment.centerLeft,
    ),
    onPressed: onTap,
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titre,
                style: context.typo.titreUne.copyWith(
                  fontSize: grand ? 31 : 23,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                texte,
                style: context.typo.resume.copyWith(
                  fontSize: grand ? 18 : 15,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
        Icon(Icons.chevron_right, color: context.encres.rouge),
      ],
    ),
  );
}

class _Nuit extends StatelessWidget {
  const _Nuit();

  @override
  Widget build(BuildContext context) => const EnDeux(
    debut: [
      TitrePage(
        'Un papier plus sombre le soir ?',
        note:
            'L’édition de nuit : fond brun, encre claire. Elle reste éteinte '
            'si vous ne touchez à rien. « Toujours » vous la montre tout de '
            'suite.',
      ),
    ],
    suite: [ChoixNuit()],
  );
}

class _Appareils extends StatelessWidget {
  const _Appareils();

  @override
  Widget build(BuildContext context) => const EnDeux(
    debut: [
      TitrePage(
        'Qu’avez-vous à la maison ?',
        note:
            'Le journal mettra de côté les failles, les mises à jour et les '
            'changements de prix qui vous touchent.',
      ),
    ],
    suite: [MesAppareils(ouvert: true)],
  );
}

class _Avis extends StatelessWidget {
  const _Avis();

  @override
  Widget build(BuildContext context) => const EnDeux(
    debut: [
      TitrePage(
        'Les notifications de votre choix',
        note:
            'Tout est éteint au départ, et le journal marche très bien sans. '
            'Si vous en voulez, choisissez lesquelles : votre téléphone vous '
            'demandera alors son autorisation.',
      ),
    ],
    suite: [ChoixAvis()],
  );
}
