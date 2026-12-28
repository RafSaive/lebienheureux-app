import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../config.dart';
import '../models/article.dart';
import '../services/courrier.dart';
import '../theme.dart';
import 'ecran.dart';

/// « Écrire au capybara » : trois boutons au bas de chaque article.
class CourrierDuCapybara extends StatelessWidget {
  const CourrierDuCapybara({super.key, this.article});

  final Article? article;

  static const _icones = {
    Motif.question: Icons.help_outline_rounded,
    Motif.erreur: Icons.edit_note_rounded,
    Motif.alerte: Icons.campaign_outlined,
  };

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final motif in Motif.values)
        LigneLien(
          icone: _icones[motif],
          titre: motif.titre,
          onTap: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            builder: (_) => _FeuilleCourrier(motif: motif, article: article),
          ),
        ),
    ],
  );
}

class _FeuilleCourrier extends StatefulWidget {
  const _FeuilleCourrier({required this.motif, this.article});

  final Motif motif;
  final Article? article;

  @override
  State<_FeuilleCourrier> createState() => _FeuilleCourrierState();
}

class _FeuilleCourrierState extends State<_FeuilleCourrier> {
  bool _telephone = false;
  XFile? _capture;

  Future<void> _ajouter() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    );
    if (image != null && mounted) setState(() => _capture = image);
  }

  Future<void> _ecrire() async {
    final navigateur = Navigator.of(context);
    final messager = ScaffoldMessenger.of(context);
    final ouvert = await Courrier.ecrire(
      sujet: Courrier.sujet(widget.motif, widget.article),
      texte: Courrier.texte(
        widget.motif,
        widget.article,
        appareil: _telephone ? await Courrier.appareil() : null,
      ),
      piece: _capture?.path,
    );
    navigateur.pop();
    if (ouvert) return;
    await Clipboard.setData(
      const ClipboardData(text: AppConfig.adresseCapybara),
    );
    messager.showSnackBar(
      const SnackBar(
        content: Text(
          'Aucune messagerie sur ce téléphone. L’adresse '
          '${AppConfig.adresseCapybara} est copiée.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          TitrePage(widget.motif.titre, note: widget.motif.explication),
          LigneInterrupteur(
            titre: 'Ajouter le modèle de mon téléphone',
            texte: 'Utile si quelque chose ne marche pas chez vous.',
            valeur: _telephone,
            onChanged: (v) => setState(() => _telephone = v),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  _capture == null
                      ? 'Une capture d’écran aide souvent.'
                      : 'Une image sera jointe.',
                  style: context.typo.note,
                ),
              ),
              TextButton(
                onPressed: _capture == null
                    ? _ajouter
                    : () => setState(() => _capture = null),
                child: Text(_capture == null ? 'Ajouter' : 'Retirer'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _ecrire,
            child: const Text('Préparer l’e-mail'),
          ),
          const SizedBox(height: 10),
          Text(
            'L’e-mail s’ouvre dans votre messagerie. Vous le relisez, et c’est '
            'vous qui l’envoyez.',
            style: context.typo.note,
          ),
        ],
      ),
    ),
  );
}
