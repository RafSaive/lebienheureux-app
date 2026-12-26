import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../screens/search_screen.dart';
import '../services/lexique.dart';
import '../theme.dart';

/// Ouvre l'explication d'un mot souligné en pointillé.
void montrerMot(BuildContext context, String forme) {
  final mot = context.read<Lexique>().chercher(forme);
  if (mot == null) return;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => MotExplique(mot: mot),
  );
}

/// Deux phrases, un exemple, et de quoi aller plus loin.
class MotExplique extends StatelessWidget {
  const MotExplique({super.key, required this.mot});

  final Mot mot;

  @override
  Widget build(BuildContext context) {
    final typo = context.typo;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('LE MOT EXPLIQUÉ', style: typo.signe),
            const SizedBox(height: 4),
            Text(mot.mot, style: typo.titreUne),
            const SizedBox(height: 10),
            Text(mot.sens, style: typo.resume.copyWith(fontSize: 17)),
            if (mot.exemple.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                mot.exemple,
                style: typo.chapo.copyWith(fontSize: 18, height: 1.35),
              ),
            ],
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () => Navigator.of(context)
                  ..pop()
                  ..push(
                    MaterialPageRoute<void>(
                      builder: (_) => SearchScreen(depart: mot.mot),
                    ),
                  ),
                child: const Text('Les articles qui en parlent ›'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
