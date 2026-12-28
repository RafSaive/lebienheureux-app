import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../config.dart';
import '../services/local_store.dart';
import '../services/petits_widgets.dart';
import '../services/wp_api.dart';
import '../state/a_faire_controller.dart';
import '../state/dossiers_controller.dart';
import '../state/feed_controller.dart';
import '../state/horloge.dart';
import '../state/journal_controller.dart';
import '../state/memoire.dart';
import '../state/pause_controller.dart';
import '../state/reglages.dart';
import 'avertisseur.dart';

/// La vérification en arrière-plan : quelques fois par jour, ou tous les quarts
/// d'heure pour qui demande chaque nouvel article, quand le téléphone
/// le permet, et seulement si un widget est posé ou une notification allumée.
@pragma('vm:entry-point')
void verifierEnFond() {
  Workmanager().executeTask((tache, _) async {
    WidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('fr_FR');
    final prefs = await SharedPreferences.getInstance();
    final reglages = Reglages(prefs);
    final store = LocalStore(prefs, dossier: await dossierDeLApp());
    final api = WpApi();
    for (final etape in [
      () async {
        if (!await PetitsWidgets.poses()) return;
        final maintenant = DateTime.now();
        if (!widgetsPerimes(store, maintenant)) return;
        await rafraichirWidgets(api, store, reglages);
        await store.ecrire(_cleWidgets, maintenant.toIso8601String());
      },
      () => AvertisseurTelephone().verifier(api, store, reglages),
    ]) {
      try {
        await etape();
      } on Object catch (e) {
        debugPrint('Vérification en arrière-plan : $e');
      }
    }
    return true;
  });
}

const _cleWidgets = 'widgets_le';

/// Qui demande chaque nouvel article fait passer la vérification tous les
/// quarts d'heure. Les widgets, eux, rechargent toute la une : ils gardent leur
/// rythme de quelques fois par jour, pour la batterie et le forfait.
bool widgetsPerimes(LocalStore store, DateTime maintenant) {
  final json = store.lire(_cleWidgets);
  final dernier = json is String ? DateTime.tryParse(json) : null;
  return dernier == null ||
      maintenant.difference(dernier).abs() > const Duration(minutes: 165);
}

/// Recompose la pause comme le ferait l'app ouverte, et la donne aux widgets :
/// l'annonce de l'écran d'accueil est celle qu'on trouvera en la touchant.
Future<void> rafraichirWidgets(
  WpApi api,
  LocalStore store,
  Reglages reglages, {
  DateTime Function() maintenant = DateTime.now,
  PetitsWidgets? widgets,
}) async {
  final une = FeedController(
    api,
    store,
    cacheKey: 'home',
    perPage: AppConfig.perPageUne,
  );
  final journal = JournalController(api, store);
  final aFaire = AFaireController(api, store, reglages, maintenant: maintenant);
  await (une.start(), journal.init(), aFaire.init()).wait;

  final horloge = Horloge(maintenant: maintenant);
  final dossiers = DossiersController(journal, store, reglages);
  final pause = PauseController(
    feed: une,
    memoire: Memoire(store, maintenant: maintenant),
    aFaire: aFaire,
    dossiers: dossiers,
    horloge: horloge,
    reglages: reglages,
    store: store,
  );
  await (widgets ?? PetitsWidgets()).publier(
    pause: pause.pause,
    moment: horloge.moment,
    echeance: aFaire.prochaine,
    dossier: dossiers.premierSuivi,
  );
}
