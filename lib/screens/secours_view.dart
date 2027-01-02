import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/secours.dart';
import '../services/liens.dart';
import '../state/reglages.dart';
import '../theme.dart';
import '../widgets/ecran.dart';
import '../widgets/journal_bits.dart';
import '../widgets/mise_en_page.dart';
import '../widgets/touche.dart';
import 'labo_screen.dart';

/// L'onglet « Secours » : les outils du Labo en icônes, puis « Que s'est-il
/// passé ? ». Tout est dans l'app, donc tout s'ouvre sans internet.
class SecoursView extends StatelessWidget {
  const SecoursView({super.key});

  @override
  Widget build(BuildContext context) {
    return DoublePage(
      nom: 'secours',
      enTete: true,
      debut: [
        const OutilsDuLabo(),
        const SizedBox(height: 24),
        const TitrePage(
          'Que s’est-il passé ?',
          note: 'Respirez. Cette page s’ouvre même sans internet.',
        ),
        for (final f in fichesSecours) ...[
          _BoutonFiche(f),
          const SizedBox(height: 10),
        ],
      ],
      suite: [
        const SizedBox(height: 6),
        const CarteCardStop(),
        const SizedBox(height: 14),
        const BoutonGeste(GesteSecours.safeonweb),
        const SizedBox(height: 10),
        const BoutonGeste(GesteSecours.proche),
        const SizedBox(height: 16),
        Text(
          'Numéros et adresses vérifiés le $verifieLe. Ils valent pour la '
          'Belgique.',
          style: context.typo.note,
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () => ouvrirArticleParId(context, ficheFrigo),
            child: const Text('La feuille à coller sur le frigo ›'),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Un message, un lien ou une photo à vérifier ? Depuis n’importe '
          'quelle app, touchez Partager, puis Le Bien Heureux.',
          style: context.typo.note,
        ),
      ],
    );
  }
}

/// Les quatre outils du Labo, comme des apps : une icône, un nom court. Sur un
/// petit écran ou en grands caractères, deux par ligne, puis un seul.
class OutilsDuLabo extends StatelessWidget {
  const OutilsDuLabo({super.key});

  static const _outils = [
    (OutilLabo.loupe, Icons.policy_outlined, 'Arnaque ou pas ?'),
    (OutilLabo.lien, Icons.link_rounded, 'Nettoyer un lien'),
    (OutilLabo.qr, Icons.qr_code_scanner_rounded, 'Lire un QR code'),
    (OutilLabo.photo, Icons.no_photography_outlined, 'Photo sans lieu'),
  ];

  static const _blanc = 8.0;

  @override
  Widget build(BuildContext context) {
    // La place du mot le plus long, « Nettoyer ».
    final mot = MediaQuery.textScalerOf(context).scale(60) + 4;
    return LayoutBuilder(
      builder: (context, place) {
        final parLigne = [4, 2, 1].firstWhere(
          (n) => (place.maxWidth - _blanc * (n - 1)) / n >= mot,
          orElse: () => 1,
        );
        final cote = (place.maxWidth - _blanc * (parLigne - 1)) / parLigne;
        return Wrap(
          spacing: _blanc,
          runSpacing: 14,
          children: [
            for (final (outil, icone, nom) in _outils)
              SizedBox(
                width: cote - .01,
                child: Touche(
                  onTap: () => ouvrirLabo(context, outil),
                  child: Column(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: context.encres.plein,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Icon(
                          icone,
                          size: 31,
                          color: context.encres.surPlein,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        nom,
                        textAlign: TextAlign.center,
                        style: context.typo.bouton.copyWith(
                          fontSize: 13,
                          height: 1.2,
                          color: context.encres.encreDoux,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _BoutonFiche extends StatelessWidget {
  const _BoutonFiche(this.fiche);

  final FicheSecours fiche;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(60),
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    onPressed: () => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => FicheScreen(fiche: fiche))),
    child: Row(
      children: [
        Expanded(
          child: Text(
            fiche.question,
            style: context.typo.bouton.copyWith(fontSize: 17),
          ),
        ),
        const SizedBox(width: 8),
        Icon(Icons.chevron_right, color: context.encres.rouge),
      ],
    ),
  );
}

/// Le gros bouton rouge. Il compose le numéro ; rien d'autre.
class CarteCardStop extends StatelessWidget {
  const CarteCardStop({super.key});

  @override
  Widget build(BuildContext context) {
    // Rouge plein, de jour comme de nuit : c'est le bouton d'urgence.
    const fond = Color(0xFFA70003);
    const encre = Color(0xFFFFFFFF);
    final typo = context.typo;
    return Semantics(
      button: true,
      label: 'Appeler Fraudstop ou Card Stop, $cardStopAffiche',
      excludeSemantics: true,
      onTap: () => appeler(context, cardStopNumero, cardStopAffiche),
      child: Material(
        color: fond,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => appeler(context, cardStopNumero, cardStopAffiche),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Appeler Fraudstop ou Card Stop',
                  style: typo.bouton.copyWith(color: encre, fontSize: 17),
                ),
                const SizedBox(height: 4),
                Text(
                  cardStopAffiche,
                  style: typo.titreArticle.copyWith(
                    color: encre,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Le même numéro pour les banques belges, jour et nuit : bloquer '
                  'une carte, ou l’accès à votre banque',
                  style: typo.note.copyWith(color: encre),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Compose un numéro ; sur un appareil sans téléphone, le montre en grand.
Future<void> appeler(
  BuildContext context,
  String numero,
  String affiche,
) async {
  final uri = Uri(scheme: 'tel', path: numero);
  var parti = false;
  try {
    parti = await launchUrl(uri);
  } on Object {
    parti = false;
  }
  if (parti || !context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(affiche, style: context.typo.titreArticle),
      content: Text(
        'Cet appareil ne sait pas téléphoner. Composez ce numéro sur un autre '
        'téléphone.',
        style: context.typo.resume,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Fermer'),
        ),
      ],
    ),
  );
}

/// Une fiche : les gestes dans l'ordre, chacun avec son bouton.
class FicheScreen extends StatelessWidget {
  const FicheScreen({super.key, required this.fiche});

  final FicheSecours fiche;

  @override
  Widget build(BuildContext context) {
    final typo = context.typo;
    return Ecran(
      titre: 'Secours',
      aGauche: 4,
      enfants: [
        Text(fiche.question, style: typo.titrePage),
        const SizedBox(height: 10),
        Encart(
          child: Text(fiche.calme, style: typo.resume.copyWith(fontSize: 17)),
        ),
        const SizedBox(height: 20),
        for (final (i, etape) in fiche.etapes.indexed) ...[
          if (i > 0) const Filet(margin: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: MediaQuery.textScalerOf(context).scale(34),
                child: Text(
                  '${i + 1}.',
                  style: typo.titreUne.copyWith(color: context.encres.rouge),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(etape.titre, style: typo.titreUne),
                    const SizedBox(height: 6),
                    Text(
                      etape.texte,
                      style: typo.resume.copyWith(fontSize: 17),
                    ),
                    if (etape.geste case final geste?) ...[
                      const SizedBox(height: 12),
                      BoutonGeste(geste),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 24),
        Text(
          'Vérifié le $verifieLe. Cette fiche ne remplace ni votre banque, ni '
          'la police.',
          style: typo.note,
        ),
      ],
    );
  }
}

/// Le bouton d'une étape : Card Stop, un proche, Safeonweb, ConsumerConnect.
class BoutonGeste extends StatelessWidget {
  const BoutonGeste(this.geste, {super.key});

  final GesteSecours geste;

  @override
  Widget build(BuildContext context) {
    switch (geste) {
      case GesteSecours.cardStop:
        return const CarteCardStop();
      case GesteSecours.safeonweb:
        return OutlinedButton(
          onPressed: () => _safeonweb(context),
          child: const Text('Transférer un message suspect'),
        );
      case GesteSecours.consumerConnect:
        return OutlinedButton(
          onPressed: () => ouvrirDehors(Uri.parse(consumerConnect)),
          child: const Text('Ouvrir ConsumerConnect'),
        );
      case GesteSecours.proche:
        final reglages = context.watch<Reglages>();
        if (reglages.procheNumero.isEmpty) {
          return OutlinedButton(
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: context.encres.encrePale),
            ),
            onPressed: () => remplirProche(context),
            child: const Text('Le proche à appeler : à remplir'),
          );
        }
        final nom = reglages.procheNom.isEmpty
            ? 'mon proche'
            : reglages.procheNom;
        return Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => appeler(
                  context,
                  reglages.procheNumero.replaceAll(RegExp(r'[^\d+]'), ''),
                  reglages.procheNumero,
                ),
                icon: const Icon(Icons.call_rounded),
                label: Text('Appeler $nom'),
              ),
            ),
            IconButton(
              tooltip: 'Modifier le proche à appeler',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => remplirProche(context),
            ),
          ],
        );
    }
  }

  Future<void> _safeonweb(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              const TitrePage('Transférer à Safeonweb'),
              Text(
                'Un e-mail suspect : transférez-le depuis votre boîte à '
                '$safeonwebAdresse.\n\n'
                'Un SMS ou un message : faites une capture d’écran, puis '
                'envoyez-la à la même adresse.\n\n'
                'Safeonweb, le service du Centre pour la Cybersécurité '
                'Belgique, s’en sert pour faire bloquer les faux sites. '
                'Ensuite, supprimez le message.',
                style: context.typo.resume.copyWith(fontSize: 17),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => ouvrirDehors(
                  Uri(
                    scheme: 'mailto',
                    path: safeonwebAdresse,
                    query: 'subject=${Uri.encodeComponent('Message suspect')}',
                  ),
                ),
                child: const Text('Écrire à Safeonweb'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> remplirProche(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      child: FormulaireProche(onFini: () => Navigator.of(context).pop()),
    ),
  ),
);

/// Le proche qu'on appelle avant de payer. Il reste sur ce téléphone.
class FormulaireProche extends StatefulWidget {
  const FormulaireProche({super.key, this.onFini});

  final VoidCallback? onFini;

  @override
  State<FormulaireProche> createState() => _FormulaireProcheState();
}

class _FormulaireProcheState extends State<FormulaireProche> {
  late final Reglages _reglages = context.read<Reglages>();
  late final _nom = TextEditingController(text: _reglages.procheNom);
  late final _numero = TextEditingController(text: _reglages.procheNumero);

  @override
  void dispose() {
    _nom.dispose();
    _numero.dispose();
    super.dispose();
  }

  void _garder() => _reglages.setProche(_nom.text, _numero.text);

  @override
  Widget build(BuildContext context) {
    InputDecoration champ(String label, String exemple) => InputDecoration(
      labelText: label,
      hintText: exemple,
      labelStyle: context.typo.note,
      border: const OutlineInputBorder(),
    );
    return EnDeux(
      debut: const [
        TitrePage(
          'Le proche à appeler',
          note:
              'Quelqu’un à qui parler avant de payer, ou quand on panique. Le '
              'numéro reste sur cet appareil.',
        ),
      ],
      suite: [
        TextField(
          controller: _nom,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          style: context.typo.bouton,
          decoration: champ('Prénom', 'Camille'),
          onChanged: (_) => _garder(),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _numero,
          keyboardType: TextInputType.phone,
          style: context.typo.bouton,
          decoration: champ('Numéro', '0470 12 34 56'),
          onChanged: (_) => _garder(),
        ),
        if (widget.onFini != null) ...[
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              _garder();
              widget.onFini!();
            },
            child: const Text('Garder'),
          ),
        ],
      ],
    );
  }
}
