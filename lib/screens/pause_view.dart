import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../ecoute/ecoute_controller.dart';
import '../models/appareils.dart';
import '../models/article.dart';
import '../services/compteur.dart';
import '../services/emporteur.dart';
import '../services/pause.dart';
import '../services/wp_api.dart';
import '../state/dossiers_controller.dart';
import '../state/feed_controller.dart';
import '../state/horloge.dart';
import '../state/memoire.dart';
import '../state/pause_controller.dart';
import '../state/reglages.dart';
import '../theme.dart';
import '../util/attentions.dart';
import '../util/dates.dart';
import '../widgets/ecran.dart';
import '../widgets/journal_bits.dart';
import '../widgets/mise_en_page.dart';
import '../widgets/journal_plie.dart';
import '../widgets/skeleton.dart';
import '../widgets/tiles.dart';
import '../widgets/touche.dart';
import 'changements_screen.dart';

/// La pause : une question, quelques articles, une fin.
class PauseView extends StatelessWidget {
  const PauseView({super.key, required this.onTout, required this.onRefresh});

  /// « Tout le journal » : la une complète, demandée du `haut` de la page ou à
  /// la `fin` de la pause.
  final ValueChanged<String> onTout;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final controleur = context.watch<PauseController>();
    final feed = context.watch<FeedController>();
    final horloge = context.watch<Horloge>();
    final pause = controleur.pause;
    final ouvert = deuxPages(context) != null;
    final jour = dateLongue(horloge.maintenant);
    final edition = horloge.moment.libelle;

    if (pause == null && feed.loading) return const UneSkeleton();
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: DoublePage(
        nom: 'pause',
        haut: 0,
        debut: [
          Folio(ouvert ? jour : '$jour · $edition'),
          const SizedBox(height: 18),
          if (pause == null)
            CapybaraMessage(
              title: 'Pas de réseau dans la pièce ?',
              text:
                  '${feed.error ?? ''}\n'
                          'Le journal arrive dès que la connexion revient.'
                      .trim(),
              action: 'Réessayer',
              onAction: onRefresh,
            )
          else ...[
            Semantics(
              header: true,
              child: Text(
                'Vous avez combien de temps ?',
                style: context.typo.titreUne,
              ),
            ),
            const SizedBox(height: 12),
            ChoixDuree(onTout: () => onTout('haut')),
            ArticlesDeLaPause(
              pause: pause,
              articles: ouvert ? pause.articles.take(1) : pause.articles,
            ),
            if (pause.articles.isNotEmpty) ...[
              const SizedBox(height: 10),
              BoutonEcouterPause(pause: pause),
            ],
            // Le journal ouvert : la une et le mot de la fin à gauche, les
            // autres articles et la suite du journal en face.
            if (ouvert) ...const [
              SizedBox(height: 24),
              _MotDeLaFin(),
              SizedBox(height: 14),
              _CommentChoisi(),
            ],
          ],
        ],
        suite: [
          if (ouvert)
            Folio('${edition[0].toUpperCase()}${edition.substring(1)}'),
          if (pause != null) ...[
            if (ouvert && pause.articles.length > 1)
              ArticlesDeLaPause(pause: pause, articles: pause.articles.skip(1)),
            const _Changements(),
            const SizedBox(height: 24),
            if (!ouvert) ...const [_MotDeLaFin(), SizedBox(height: 12)],
            _LeReste(onTap: () => onTout('fin')),
            if (!ouvert) ...const [SizedBox(height: 14), _CommentChoisi()],
          ],
        ],
      ),
    );
  }
}

/// 2, 5 ou 10 minutes ; et, pour qui a tout son temps, tout le journal.
class ChoixDuree extends StatelessWidget {
  const ChoixDuree({super.key, this.onTout, this.apresChoix});

  /// « Tout lire » : absent, on ne choisit qu'une durée.
  final VoidCallback? onTout, apresChoix;

  /// Sur une ligne, quitte à serrer un peu le « 10 min » des petits écrans.
  static Widget _duree(int minutes) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text('$minutes min', maxLines: 1),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PauseController>();
    // En grands caractères, quatre boutons ne tiennent plus côte à côte.
    final grands = MediaQuery.textScalerOf(context).scale(10) > 12;
    final durees = Row(
      children: [
        for (final (i, minutes) in Pause.choix.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: MergeSemantics(
              child: Semantics(
                selected: apresChoix == null && c.minutes == minutes,
                child: apresChoix == null && c.minutes == minutes
                    ? FilledButton(
                        style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                        onPressed: () => _choisir(context, minutes),
                        child: _duree(minutes),
                      )
                    : OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                        ),
                        onPressed: () => _choisir(context, minutes),
                        child: _duree(minutes),
                      ),
              ),
            ),
          ),
        ],
        if (onTout != null && !grands) ...[
          const SizedBox(width: 8),
          Expanded(child: _toutLire(context)),
        ],
      ],
    );
    if (onTout == null || !grands) return durees;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [durees, const SizedBox(height: 8), _toutLire(context)],
    );
  }

  Widget _toutLire(BuildContext context) => OutlinedButton(
    style: OutlinedButton.styleFrom(
      padding: EdgeInsets.zero,
      foregroundColor: context.encres.rouge,
      side: BorderSide(color: context.encres.rouge),
    ),
    onPressed: () {
      HapticFeedback.selectionClick();
      onTout!();
    },
    child: const FittedBox(
      fit: BoxFit.scaleDown,
      child: Text('Tout lire', maxLines: 1),
    ),
  );

  void _choisir(BuildContext context, int minutes) {
    HapticFeedback.selectionClick();
    final pause = context.read<PauseController>();
    if (pause.minutes != minutes) {
      context.read<Compteur>().pauseChoisie(minutes);
    }
    pause.choisir(minutes);
    apresChoix?.call();
  }
}

/// « Vous l'aviez lu, il a changé » : une ligne, seulement quand c'est vrai.
class _Changements extends StatelessWidget {
  const _Changements();

  @override
  Widget build(BuildContext context) {
    final changements = context.watch<Memoire>().changements;
    if (changements.isEmpty) return const SizedBox.shrink();
    final premier = changements.first;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Encart(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const ChangementsScreen()),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    changements.length == 1
                        ? 'Vous l’aviez lu, il a changé'
                        : 'Vous les aviez lus, ils ont changé : '
                              '${changements.length} articles',
                    style: context.typo.signe.copyWith(fontSize: 13),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    premier.article.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.typo.titreCarte.copyWith(fontSize: 18),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: context.encres.rouge),
          ],
        ),
      ),
    );
  }
}

/// Les articles choisis, dans l'ordre. Un article ouvert pâlit et se coche.
class ArticlesDeLaPause extends StatelessWidget {
  const ArticlesDeLaPause({
    super.key,
    required this.pause,
    required this.articles,
  });

  final Pause pause;

  /// Ceux de cette page : tous, ou une partie quand le journal est ouvert.
  final Iterable<Article> articles;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, a) in articles.indexed)
        _LignePause(
          article: a,
          liste: pause.articles,
          premier: a == pause.articles.first,
          filet: i > 0,
        ),
      if (pause.articles.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: Text(
            'Vous avez ouvert tout ce qui est paru depuis deux jours. Le '
            'capybara est impressionné.',
            style: context.typo.resume.copyWith(fontSize: 17),
          ),
        ),
    ],
  );
}

class _LignePause extends StatelessWidget {
  const _LignePause({
    required this.article,
    required this.liste,
    required this.premier,
    required this.filet,
  });

  final Article article;
  final List<Article> liste;
  final bool premier;

  /// Un filet le sépare de l'article du dessus.
  final bool filet;

  @override
  Widget build(BuildContext context) {
    final a = article;
    final e = context.encres;
    final typo = context.typo;
    final lecture = context.watch<Memoire>().lecture(a.id);
    final lu = lecture != null;
    final entame = lu && lecture.position > 0.05 && lecture.position < 0.85;
    final rendezVous = a.estBricABrac;

    final signe = rendezVous
        ? 'LE RENDEZ-VOUS DU SOIR'
        : [
            ?a.rubrique?.toUpperCase(),
            '${a.readingMinutes} MIN',
            ?_pourVous(context),
          ].join(' · ');

    final textes = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                signe,
                style: typo.signe.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: lu ? e.encrePale : null,
                ),
              ),
            ),
            if (lu) ...[
              Icon(
                entame ? Icons.timelapse_rounded : Icons.check_rounded,
                size: 16,
                color: e.encrePale,
              ),
              const SizedBox(width: 4),
              Text(entame ? 'commencé' : 'lu', style: typo.credit),
            ],
          ],
        ),
        const SizedBox(height: 3),
        Text(
          a.mark.isEmpty ? a.title : '${a.mark} ${a.title}',
          style: (premier ? typo.titreUne : typo.titreCarte).copyWith(
            fontSize: premier ? null : 20,
            color: lu ? e.encrePale : null,
          ),
        ),
        if (premier && !lu && a.excerpt.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(a.excerpt, style: typo.resume.copyWith(fontSize: 16.5)),
        ],
      ],
    );

    return Touche(
      onTap: () => openArticle(context, liste, a),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (filet) const Filet(margin: 14) else const SizedBox(height: 14),
          if (premier) ...[
            if (a.imageUrl ?? a.thumbUrl case final url?) ...[
              Opacity(
                opacity: lu ? AvecVignette.palie : 1,
                child: ArticleImage(url: url, semanticLabel: a.imageAlt),
              ),
              if (a.imageCredit.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(a.imageAuteur, style: typo.credit),
                ),
              const SizedBox(height: 10),
            ],
            textes,
          ] else
            AvecVignette(article: a, pale: lu, child: textes),
        ],
      ),
    );
  }

  /// Pourquoi cet article est là : « VOTRE IPHONE », « DOSSIER SUIVI ».
  String? _pourVous(BuildContext context) {
    final ap = demandeUnGeste(article)
        ? appareilsConcernes(article, context.watch<Reglages>().appareils)
        : const <Appareil>[];
    if (ap.isNotEmpty) return 'CHEZ VOUS : ${ap.first.nom.toUpperCase()}';
    return context.watch<DossiersController>().estSuivi(article)
        ? 'DOSSIER SUIVI'
        : null;
  }
}

/// « Écouter cette pause (5 min) »
class BoutonEcouterPause extends StatelessWidget {
  const BoutonEcouterPause({
    super.key,
    required this.pause,
    this.plein = false,
  });

  final Pause pause;

  /// En grand confort, l'écoute passe en premier : bouton plein.
  final bool plein;

  @override
  Widget build(BuildContext context) {
    final ecoute = context.watch<EcouteController>();
    final enCours =
        ecoute.active && pause.articles.any((a) => ecoute.lit(a.id));
    void appuyer() {
      HapticFeedback.lightImpact();
      if (!enCours) {
        ecoute.ecouter(pause.articles);
      } else if (ecoute.enLecture) {
        ecoute.pause();
      } else {
        ecoute.reprendre();
      }
    }

    final icone = Icon(
      enCours && ecoute.enLecture
          ? Icons.pause_rounded
          : Icons.play_arrow_rounded,
      size: 26,
    );
    final texte = Text(
      enCours
          ? (ecoute.enLecture ? 'Mettre en pause' : 'Reprendre l’écoute')
          : 'Écouter cette pause (${pause.dureeEcoute} min)',
    );
    return plein
        ? FilledButton.icon(onPressed: appuyer, icon: icone, label: texte)
        : OutlinedButton.icon(onPressed: appuyer, icon: icone, label: texte);
  }
}

/// La vraie fin de la pause, dite par le capybara.
class _MotDeLaFin extends StatefulWidget {
  const _MotDeLaFin();

  @override
  State<_MotDeLaFin> createState() => _MotDeLaFinState();
}

class _MotDeLaFinState extends State<_MotDeLaFin> {
  int _touches = 0;
  String? _confidence;

  @override
  Widget build(BuildContext context) {
    final pause = context.watch<PauseController>();
    final horloge = context.watch<Horloge>();
    final (titre, texte) = Attentions.fin(pause, horloge);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MotDuCapybara(
          titre: titre,
          texte: _confidence ?? texte,
          dort: horloge.capybaraDort,
          onTap: () => setState(() {
            _confidence = Attentions.confidence(horloge.maintenant, _touches);
            _touches++;
          }),
        ),
        const SizedBox(height: 16),
        if (pause.finie)
          OutlinedButton(
            onPressed: pause.encore,
            child: const Text('Encore une pause'),
          ),
        if (horloge.capybaraDort) const _DelireNocturne(),
      ],
    );
  }
}

/// Ce qu'on peut lire ensuite, sans y être poussé : tout le journal, plié.
class _LeReste extends StatelessWidget {
  const _LeReste({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pause = context.watch<PauseController>();
    final ids = {for (final a in pause.pause!.articles) a.id};
    return JournalPlie(
      articles: [
        for (final a in context.watch<FeedController>().articles)
          if (!ids.contains(a.id)) a,
      ],
      reste: pause.restants,
      jour: context.watch<Horloge>().maintenant,
      onTap: onTap,
    );
  }
}

/// La règle du choix, pour qui la demande, et l'état du journal emporté.
class _CommentChoisi extends StatefulWidget {
  const _CommentChoisi();

  @override
  State<_CommentChoisi> createState() => _CommentChoisiState();
}

class _CommentChoisiState extends State<_CommentChoisi> {
  bool _regle = false;

  @override
  Widget build(BuildContext context) {
    final maintenant = context.watch<Horloge>().maintenant;
    final emporteur = context.watch<Emporteur>();
    final typo = context.typo;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Touche(
          onTap: () => setState(() => _regle = !_regle),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                Expanded(child: Text('Comment c’est choisi', style: typo.note)),
                Icon(
                  _regle ? Icons.expand_less : Icons.expand_more,
                  color: context.encres.encrePale,
                ),
              ],
            ),
          ),
        ),
        if (_regle) Text(Pause.regle, style: typo.note),
        if (emporteur.date case final date?)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              'Journal rangé dans cet appareil '
              '${jourRelatif(date, maintenant)} à ${heure(date)} : '
              '${emporteur.articles} articles s’ouvrent sans réseau.',
              style: typo.note,
            ),
          ),
      ],
    );
  }
}

/// À qui lit trop tard, un « délire nocturne » du journal, parfois.
class _DelireNocturne extends StatefulWidget {
  const _DelireNocturne();

  @override
  State<_DelireNocturne> createState() => _DelireNocturneState();
}

class _DelireNocturneState extends State<_DelireNocturne> {
  static const _etiquette = 28;
  Article? _article;

  @override
  void initState() {
    super.initState();
    _chercher();
  }

  Future<void> _chercher() async {
    final maintenant = context.read<Horloge>().maintenant;
    // Une nuit sur deux : une surprise attendue n'en est plus une.
    if (maintenant.day.isOdd) return;
    try {
      final index = await context.read<WpApi>().fetchIndex(
        tagId: _etiquette,
        perPage: 20,
      );
      if (!mounted || index.items.isEmpty) return;
      setState(
        () => _article = index.items[maintenant.day % index.items.length],
      );
    } on ApiException {
      // Pas de réseau : au lit.
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = _article;
    if (a == null) return const SizedBox.shrink();
    return LigneLien(
      titre: 'Vous ne dormez pas ? Un délire nocturne',
      texte: a.title,
      onTap: () => openArticle(context, [a], a),
    );
  }
}
