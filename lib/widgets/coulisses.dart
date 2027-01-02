import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../avis/avertisseur.dart';
import '../config.dart';
import '../models/echeance.dart';
import '../services/compteur.dart';
import '../services/emporteur.dart';
import '../services/local_store.dart';
import '../services/petits_widgets.dart';
import '../services/une_widget.dart';
import '../services/wp_api.dart';
import '../state/a_faire_controller.dart';
import '../state/dossiers_controller.dart';
import '../state/feed_controller.dart';
import '../state/horloge.dart';
import '../state/journal_controller.dart';
import '../state/memoire.dart';
import '../state/pause_controller.dart';
import '../state/reglages.dart';

/// Ce qui se passe derrière les pages : quand une édition arrive, on la range
/// dans le téléphone, on cherche ce qui a changé dans les articles déjà lus,
/// on met à jour les widgets et les rappels.
class Coulisses extends StatefulWidget {
  const Coulisses({super.key, required this.child});

  final Widget child;

  @override
  State<Coulisses> createState() => _CoulissesState();
}

class _CoulissesState extends State<Coulisses> with WidgetsBindingObserver {
  /// Au retour dans l'app après une absence plus longue, la une est rechargée.
  static const _perime = Duration(minutes: 15);

  final _petitsWidgets = PetitsWidgets();
  late final WpApi _api = context.read();
  late final FeedController _une = context.read();
  late final JournalController _journal = context.read();
  late final Horloge _horloge = context.read();
  late final Reglages _reglages = context.read();
  late final Memoire _memoire = context.read();
  late final AFaireController _aFaire = context.read();
  late final DossiersController _dossiers = context.read();
  late final PauseController _pause = context.read();
  late final Emporteur _emporteur = context.read();
  late final Avertisseur _avertisseur = context.read();
  late final LocalStore _store = context.read();
  late final Compteur _compteur = context.read();

  late DateTime _chargeLe = _horloge.maintenant;
  bool _chargeait = false;
  Timer? _bientot;
  String? _plan;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _horloge.demarrer();
    _memoire.noterVisite(notifier: false);
    _une.addListener(_surUne);
    _pause.addListener(_plusTard);
    _aFaire.addListener(_plusTard);
    _dossiers.addListener(_plusTard);
    _reglages.addListener(_plusTard);
    // La fin de l'accueil, ou le compteur rallumé.
    _reglages.addListener(_compteur.ouvrir);
    _pause.addListener(_surPause);
    _surUne();
    _plusTard();
    _compteur.ouvrir();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bientot?.cancel();
    _une.removeListener(_surUne);
    _pause.removeListener(_plusTard);
    _aFaire.removeListener(_plusTard);
    _dossiers.removeListener(_plusTard);
    _reglages.removeListener(_plusTard);
    _reglages.removeListener(_compteur.ouvrir);
    _pause.removeListener(_surPause);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _horloge.demarrer();
        _memoire.noterVisite();
        _compteur.ouvrir();
        // Un widget vient peut-être d'être posé.
        _plusTard();
        if (_horloge.maintenant.difference(_chargeLe) < _perime) return;
        _chargeLe = _horloge.maintenant;
        _une.refresh();
        _journal.refresh();
      case AppLifecycleState.paused:
        _horloge.arreter();
        _compteur.quitter();
      default:
    }
  }

  /// La une vient d'arriver du site (et pas seulement du téléphone).
  void _surUne() {
    final arrive = _chargeait && !_une.loading;
    _chargeait = _une.loading;
    if (!arrive || _une.offline || _une.error != null) return;
    UneWidget.refresh();
    _emporteur.emporter(_une.articles.take(AppConfig.perPageUne).toList());
    _memoire.verifier(_api, _une.articles);
    AvertisseurTelephone.retenirAffiches(_store, _une.articles);
    _aFaire.rafraichir(
      rubriques: {for (final c in _journal.categories) c.id: c.name},
    );
  }

  void _surPause() {
    final pause = _pause.pause;
    if (pause == null || !_pause.finie) return;
    _compteur.pauseFinie(pause.minutes, pause.articles.map((a) => a.id));
  }

  /// Widgets et rappels suivent les changements, groupés : cocher cinq
  /// appareils ne reprogramme pas cinq fois.
  void _plusTard() {
    _bientot?.cancel();
    _bientot = Timer(const Duration(seconds: 1), () {
      _petitsWidgets.publier(
        pause: _pause.pause,
        moment: _horloge.moment,
        echeance: _aFaire.prochaine,
        dossier: _dossiers.premierSuivi,
      );
      _programmer();
    });
  }

  Future<void> _programmer() async {
    final widgets = await PetitsWidgets.poses();
    if (!mounted) return;
    final rappels = _aFaire.aRappeler;
    final jour = _horloge.maintenant;
    final plan = [
      widgets,
      '${jour.year}-${jour.month}-${jour.day}',
      for (final a in Avis.values) _reglages.avis(a),
      _reglages.dossiers.isEmpty,
      _reglages.appareils.isEmpty,
      for (final Echeance e in rappels) '${e.id} ${e.date}',
    ].join('|');
    if (plan == _plan) return;
    _plan = plan;
    _avertisseur.programmer(_reglages, rappels, widgets: widgets);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
