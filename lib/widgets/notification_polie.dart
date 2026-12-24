import 'package:flutter/material.dart';

import '../services/petits_widgets.dart';
import '../theme.dart';
import 'ecran.dart';

/// « La notification polie » : ce qu'est un widget, lesquels existent, et
/// comment en poser un.
class NotificationPolie extends StatefulWidget {
  const NotificationPolie({super.key});

  @override
  State<NotificationPolie> createState() => _NotificationPolieState();
}

class _NotificationPolieState extends State<NotificationPolie> {
  bool _peutPoser = false;

  @override
  void initState() {
    super.initState();
    PetitsWidgets.peutPoser().then((v) {
      if (mounted) setState(() => _peutPoser = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final typo = context.typo;
    final ios = Theme.of(context).platform == TargetPlatform.iOS;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TitrePage(
          'La notification polie',
          note:
              'Elle ne sonne pas, ne vibre pas et n’interrompt personne. C’est '
              'un widget : le journal attend sur votre écran d’accueil, et '
              'vous le voyez quand vous regardez.',
        ),
        const _Apercu(),
        const SizedBox(height: 18),
        for (final w in PetitWidget.values)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(w.nom, style: typo.bouton),
                      const SizedBox(height: 2),
                      Text(w.texte, style: typo.note),
                    ],
                  ),
                ),
                if (_peutPoser)
                  TextButton(
                    onPressed: () => PetitsWidgets.poser(w),
                    child: const Text('Ajouter'),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 10),
        Encart(
          child: Text(
            ios
                ? 'Pour l’ajouter : restez appuyé sur un endroit vide de '
                      'l’écran d’accueil, touchez « Modifier », puis « Ajouter '
                      'un widget », et cherchez Le Bien Heureux. Il se pose '
                      'aussi sur l’écran verrouillé.'
                : 'Pour l’ajouter à la main : restez appuyé sur un endroit '
                      'vide de l’écran d’accueil, touchez « Widgets », puis '
                      'cherchez Le Bien Heureux.',
            style: typo.resume,
          ),
        ),
      ],
    );
  }
}

/// Le widget « Votre pause est prête », dessiné comme sur l'écran d'accueil.
class _Apercu extends StatelessWidget {
  const _Apercu();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Center(
      child: Theme(
        data: buildTheme(Encres.jour()),
        child: Builder(
          builder: (context) => Container(
            width: 300,
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
            decoration: BoxDecoration(
              color: context.encres.papier,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: context.encres.filet),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x26000000),
                  blurRadius: 18,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                Image.asset('assets/brand/capybara.png', width: 58),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'VOTRE PAUSE EST PRÊTE',
                        style: context.typo.signe.copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Trois articles, cinq minutes',
                        style: context.typo.titreCarte.copyWith(fontSize: 18),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
