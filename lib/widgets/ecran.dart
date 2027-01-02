import 'package:flutter/material.dart';

import '../screens/home_shell.dart' show OngletsDuJournal;
import '../theme.dart';
import 'barre_ecoute.dart';
import 'manchette.dart';
import 'mise_en_page.dart';
import 'touche.dart';

/// Un écran ouvert par-dessus le journal : titre en petites capitales, contenu
/// défilant, et l'écoute en cours qui reste sous la main.
class Ecran extends StatelessWidget {
  const Ecran({
    super.key,
    required this.titre,
    this.enfants,
    this.aGauche = 1,
    this.corps,
    this.actions = const [],
    this.onglet,
  }) : assert((enfants == null) != (corps == null));

  final String titre;

  /// Lignes d'une page simple.
  final List<Widget>? enfants;

  /// Combien restent sur la page de gauche quand le journal est ouvert. Une
  /// ligne seule prend toute la largeur et s'arrange elle-même du pli.
  final int aGauche;

  /// Ou un contenu qui gère son propre défilement.
  final Widget? corps;
  final List<Widget> actions;

  /// Une page du journal dit de quel onglet elle vient : elle garde les onglets
  /// en bas et commence par l'[EnTete]. Un outil garde son titre en haut.
  final String? onglet;

  @override
  Widget build(BuildContext context) {
    final onglet = this.onglet;
    final contenu = corps ?? Builder(builder: _simple);
    if (onglet != null) {
      return _PageDuJournal(actions: actions, onglet: onglet, corps: contenu);
    }
    return Scaffold(
      appBar: BarreDeTitre(titre: titre, actions: actions),
      body: Cadre(child: contenu),
      bottomNavigationBar: const BarreEcoute(seule: true),
    );
  }

  Widget _simple(BuildContext context) {
    final lignes = enfants!;
    if (lignes.length > 1) {
      return DoublePage(
        nom: titre,
        enTete: onglet != null,
        haut: onglet == null ? 20 : 8,
        bas: 40,
        debut: lignes.take(aGauche).toList(),
        suite: lignes.skip(aGauche).toList(),
      );
    }
    final marge = margeDePage(context);
    return ListView(
      padding: EdgeInsets.fromLTRB(marge, 20, marge, 40),
      children: lignes,
    );
  }
}

/// Une page ouverte sans quitter le journal. L'en-tête est dans la page ; quand
/// il est monté, la manchette revient en petit dans la barre.
class _PageDuJournal extends StatefulWidget {
  const _PageDuJournal({
    required this.actions,
    required this.onglet,
    required this.corps,
  });
  final List<Widget> actions;
  final String onglet;
  final Widget corps;

  @override
  State<_PageDuJournal> createState() => _PageDuJournalState();
}

class _PageDuJournalState extends State<_PageDuJournal> {
  final _monte = ValueNotifier(false);

  @override
  void dispose() {
    _monte.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surLeCote = coteDesOnglets(context) != null;
    return Scaffold(
      appBar: BarreDeTitre(
        espace: 0,
        filet: false,
        contenu: ValueListenableBuilder(
          valueListenable: _monte,
          builder: (context, monte, manchette) => IgnorePointer(
            ignoring: !monte,
            child: ExcludeSemantics(
              excluding: !monte,
              child: AnimatedOpacity(
                opacity: monte ? 1 : 0,
                duration: tempsDuPli(context),
                child: manchette,
              ),
            ),
          ),
          child: const ManchetteRetour(),
        ),
        actions: widget.actions,
      ),
      body: Cadre(
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.axis == Axis.vertical && n.depth == 0) {
              _monte.value = n.metrics.pixels > 40;
            }
            return false;
          },
          child: widget.corps,
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          BarreEcoute(seule: surLeCote),
          if (!surLeCote) OngletsDuJournal(choisi: widget.onglet),
        ],
      ),
    );
  }
}

/// La barre du haut, la même partout : fine, et le doigt la touche encore.
const hauteurBarre = 44.0;

/// La barre d'un écran. Son filet s'arrête avant l'heure de l'iPhone Duo, et le
/// titre se range à gauche quand le milieu de l'écran est un pli.
class BarreDeTitre extends StatelessWidget implements PreferredSizeWidget {
  const BarreDeTitre({
    super.key,
    this.titre = '',
    this.contenu,
    this.espace,
    this.actions = const [],
    this.journal = false,
    this.filet = true,
  });

  final String titre;

  /// À la place du titre : la manchette, le champ de recherche.
  final Widget? contenu;

  /// Le blanc avant ce contenu.
  final double? espace;
  final List<Widget> actions;

  /// Une page du journal : la manchette tient la place du titre, que la page
  /// porte déjà, et la toucher ramène à la une. Les outils gardent leur titre.
  final bool journal;

  /// Le trait sous la barre.
  final bool filet;

  @override
  Size get preferredSize => const Size.fromHeight(hauteurBarre + 1);

  @override
  Widget build(BuildContext context) => AppBar(
    toolbarHeight: hauteurBarre,
    title:
        contenu ??
        (journal
            ? const ManchetteRetour()
            : Text(titre.toUpperCase(), style: context.typo.etiquette)),
    titleSpacing: journal ? 0 : espace,
    centerTitle: !deuxPagesDeLarge(context),
    actions: actions,
    bottom: PreferredSize(
      preferredSize: const Size.fromHeight(1),
      child: Divider(
        height: 1,
        color: filet ? context.encres.filet : Colors.transparent,
      ),
    ),
  );
}

/// Le grand titre d'un onglet, avec une phrase d'explication dessous.
class TitrePage extends StatelessWidget {
  const TitrePage(this.titre, {super.key, this.note});

  final String titre;
  final String? note;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        header: true,
        child: Text(titre, style: context.typo.titrePage),
      ),
      if (note != null) ...[
        const SizedBox(height: 6),
        Text(note!, style: context.typo.note),
      ],
      const SizedBox(height: 16),
    ],
  );
}

/// Un encadré sur papier creux, marqué d'un trait rouge à gauche.
class Encart extends StatelessWidget {
  const Encart({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    final contenu = Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      child: child,
    );
    return Material(
      color: e.papierCreux,
      shape: Border(left: BorderSide(color: e.rouge, width: 4)),
      child: onTap == null ? contenu : Touche(onTap: onTap, child: contenu),
    );
  }
}

/// Une case à cocher dessinée comme dans un carnet, avec une vraie zone de
/// toucher autour.
class CaseAFaire extends StatelessWidget {
  const CaseAFaire({
    super.key,
    required this.fait,
    required this.onChanged,
    required this.label,
  });

  final bool fait;
  final VoidCallback onChanged;

  /// Lu par les lecteurs d'écran : « Fait : iOS 27.3.1… ».
  final String label;

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    return Semantics(
      checked: fait,
      label: label,
      child: InkResponse(
        onTap: onChanged,
        radius: 28,
        child: SizedBox.square(
          dimension: 48,
          child: Align(
            alignment: Alignment.topLeft,
            child: Container(
              width: 28,
              height: 28,
              margin: const EdgeInsets.only(top: 4),
              decoration: BoxDecoration(
                border: Border.all(
                  color: fait ? e.encrePale : e.titre,
                  width: 1.4,
                ),
                borderRadius: BorderRadius.circular(6),
              ),
              child: fait
                  ? Icon(Icons.check_rounded, size: 20, color: e.titre)
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// Un interrupteur avec son titre et son explication, sur toute la largeur.
class LigneInterrupteur extends StatelessWidget {
  const LigneInterrupteur({
    super.key,
    required this.titre,
    required this.valeur,
    required this.onChanged,
    this.texte,
  });

  final String titre;
  final String? texte;
  final bool valeur;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      onTap: onChanged == null ? null : () => onChanged!(!valeur),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titre, style: context.typo.bouton),
                  if (texte != null) ...[
                    const SizedBox(height: 3),
                    Text(texte!, style: context.typo.note),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Switch(value: valeur, onChanged: onChanged),
          ],
        ),
      ),
    ),
  );
}

/// Une ligne qui mène ailleurs : libellé, précision, chevron.
class LigneLien extends StatelessWidget {
  const LigneLien({
    super.key,
    required this.titre,
    required this.onTap,
    this.texte,
    this.icone,
    this.chevron = true,
  });

  final String titre;
  final String? texte;
  final IconData? icone;
  final bool chevron;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Touche(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        children: [
          if (icone != null) ...[
            Icon(icone, size: 24, color: context.encres.encreDoux),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titre, style: context.typo.bouton),
                if (texte != null) ...[
                  const SizedBox(height: 3),
                  Text(texte!, style: context.typo.note),
                ],
              ],
            ),
          ),
          if (chevron) ...[
            const SizedBox(width: 8),
            Icon(Icons.chevron_right, color: context.encres.rouge),
          ],
        ],
      ),
    ),
  );
}

/// Un seul choix parmi plusieurs, une ligne chacun.
class ChoixUnique<T> extends StatelessWidget {
  const ChoixUnique({
    super.key,
    required this.valeurs,
    required this.choisie,
    required this.libelle,
    required this.onChoix,
  });

  final List<T> valeurs;
  final T choisie;
  final String Function(T) libelle;
  final ValueChanged<T> onChoix;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final v in valeurs)
        MergeSemantics(
          child: Semantics(
            inMutuallyExclusiveGroup: true,
            checked: v == choisie,
            child: InkWell(
              onTap: () => onChoix(v),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(
                  children: [
                    Icon(
                      v == choisie
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      color: v == choisie
                          ? context.encres.rouge
                          : context.encres.encrePale,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(libelle(v), style: context.typo.resume),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// Des choix en pastilles : rouges quand ils sont pris.
class Pastille extends StatelessWidget {
  const Pastille({
    super.key,
    required this.label,
    required this.choisie,
    required this.onTap,
  });

  final String label;
  final bool choisie;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final e = context.encres;
    // Sur papier de nuit, l'encre rouge est claire : le texte passe en foncé.
    final fond = e.nuit ? e.rouge : const Color(0xFFA70003);
    return Semantics(
      button: true,
      selected: choisie,
      child: Material(
        color: choisie ? fond : Colors.transparent,
        shape: StadiumBorder(
          side: BorderSide(color: choisie ? fond : e.filetMoyen, width: 1.2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            child: Text(
              label,
              style: context.typo.bouton.copyWith(
                fontSize: 14.5,
                color: choisie ? e.papier : e.encreDoux,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Le capybara et sa phrase de fin, sous un double filet.
class MotDuCapybara extends StatelessWidget {
  const MotDuCapybara({
    super.key,
    required this.titre,
    required this.texte,
    this.dort = false,
    this.onTap,
  });

  final String titre;
  final String texte;
  final bool dort;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const DoubleFilet(),
      const SizedBox(height: 16),
      Row(
        children: [
          Capybara(taille: 84, dort: dort, onTap: onTap),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titre,
                  style: context.typo.resume.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(texte, style: context.typo.resume.copyWith(fontSize: 17)),
              ],
            ),
          ),
        ],
      ),
    ],
  );
}

/// Le capybara de la manchette. Après 23 h, il dort.
class Capybara extends StatelessWidget {
  const Capybara({super.key, this.taille = 84, this.dort = false, this.onTap});

  final double taille;
  final bool dort;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      'assets/brand/capybara.png',
      width: taille,
      height: taille,
      filterQuality: FilterQuality.medium,
    );
    return Semantics(
      image: true,
      label: dort ? 'Le capybara dort' : 'Le capybara',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: taille,
          height: taille,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (dort)
                ColorFiltered(
                  colorFilter: const ColorFilter.mode(
                    Color(0x660B1026),
                    BlendMode.srcATop,
                  ),
                  child: image,
                )
              else
                image,
              if (dort)
                for (final (i, t) in const [0.20, 0.27, 0.35].indexed)
                  Positioned(
                    left: taille * (0.70 + i * 0.13),
                    top: taille * (0.18 - i * 0.17),
                    child: ExcludeSemantics(
                      child: Text(
                        'z',
                        textScaler: TextScaler.noScaling,
                        style: context.typo.chapo.copyWith(
                          fontSize: taille * t,
                          height: 1,
                          color: context.encres.jaune,
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Le double filet noir qui ferme une page de journal.
class DoubleFilet extends StatelessWidget {
  const DoubleFilet({super.key});

  @override
  Widget build(BuildContext context) => Container(
    height: 4,
    decoration: BoxDecoration(
      border: Border.symmetric(
        horizontal: BorderSide(color: context.encres.titre, width: 1.2),
      ),
    ),
  );
}

/// La ligne sous la manchette : « Jeudi 24 décembre 2026 · édition de midi ».
class Folio extends StatelessWidget {
  const Folio(this.texte, {super.key});

  final String texte;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 9),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: context.encres.titre)),
    ),
    child: Text(
      texte,
      textAlign: TextAlign.center,
      style: context.typo.credit.copyWith(fontSize: 13, height: 1.3),
    ),
  );
}
