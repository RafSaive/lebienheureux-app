import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'avis/avertisseur.dart';
import 'config.dart';
import 'ecoute/ecoute_controller.dart';
import 'ecoute/enregistrements.dart';
import 'ecoute/texte_a_dire.dart';
import 'ecoute/voiture.dart';
import 'screens/accueil_screen.dart';
import 'screens/home_shell.dart';
import 'services/compteur.dart';
import 'services/emporteur.dart';
import 'services/lexique.dart';
import 'services/local_store.dart';
import 'services/wp_api.dart';
import 'state/a_faire_controller.dart';
import 'state/dossiers_controller.dart';
import 'state/edition_controller.dart';
import 'state/favorites_controller.dart';
import 'state/feed_controller.dart';
import 'state/horloge.dart';
import 'state/journal_controller.dart';
import 'state/memoire.dart';
import 'state/pause_controller.dart';
import 'state/reglages.dart';
import 'telephone.dart';
import 'theme.dart';
import 'widgets/coulisses.dart';

class LebienheureuxApp extends StatelessWidget {
  const LebienheureuxApp({
    super.key,
    required this.api,
    required this.prefs,
    required this.telephone,
  });

  final WpApi api;
  final SharedPreferences prefs;
  final Telephone telephone;

  @override
  Widget build(BuildContext context) {
    final t = telephone;
    return MultiProvider(
      providers: [
        Provider.value(value: api),
        Provider(create: (_) => LocalStore(prefs, dossier: t.dossier)),
        Provider<Avertisseur>.value(value: t.avertisseur),
        Provider.value(value: t.lexique ?? Lexique.vide),
        ChangeNotifierProvider(create: (_) => Reglages(prefs)),
        ChangeNotifierProvider(
          create: (_) => Horloge(maintenant: t.maintenant),
        ),
        Provider(
          create: (c) => Compteur(
            reglages: c.read(),
            store: c.read(),
            client: t.compteur,
            maintenant: t.maintenant,
          ),
        ),
        // Le journal se charge pendant que le lecteur répond à l'accueil.
        ChangeNotifierProvider(
          lazy: false,
          create: (c) => FeedController(
            api,
            c.read(),
            cacheKey: 'home',
            perPage: AppConfig.perPageUne,
          )..start(),
        ),
        ChangeNotifierProvider(
          lazy: false,
          create: (c) => JournalController(api, c.read())..init(),
        ),
        ChangeNotifierProvider(create: (c) => FavoritesController(c.read())),
        ChangeNotifierProvider(
          create: (c) => Memoire(c.read(), maintenant: t.maintenant),
        ),
        ChangeNotifierProvider(
          create: (c) => DossiersController(c.read(), c.read(), c.read()),
        ),
        ChangeNotifierProvider(
          create: (c) => AFaireController(
            api,
            c.read(),
            c.read(),
            maintenant: t.maintenant,
          )..init(),
        ),
        ChangeNotifierProvider(
          create: (c) => PauseController(
            feed: c.read(),
            memoire: c.read(),
            aFaire: c.read(),
            dossiers: c.read(),
            horloge: c.read(),
            reglages: c.read(),
            store: c.read(),
          ),
        ),
        ChangeNotifierProvider(create: (c) => Emporteur(c.read(), c.read())),
        Provider(create: (_) => Enregistrements(api)),
        // Dans la voiture, l'écoute se commande sans que l'app soit ouverte.
        ChangeNotifierProvider(
          lazy: false,
          create: (c) {
            final ecoute = EcouteController(
              moteur: t.moteur(c.read()),
              lecteur: t.lecteur(),
              reglages: c.read(),
              dossier: t.dossierSon,
              vitrine: t.ecranVerrouille,
              enregistrements: c.read(),
              texte: TexteADire(prononciation: t.prononciation),
              maintenant: t.maintenant,
              surEcoute: (article, voixDuJournal) => c.read<Compteur>().ecoute(
                article,
                voixDuJournal: voixDuJournal,
              ),
              surFin: (article, temps, terminee, voixDuJournal) =>
                  c.read<Compteur>().finEcoute(
                    article,
                    temps,
                    terminee: terminee,
                    voixDuJournal: voixDuJournal,
                  ),
            );
            t.ecranVerrouille?.controleur = ecoute;
            return ecoute;
          },
        ),
        ChangeNotifierProvider(
          lazy: false,
          create: (c) {
            final edition = EditionController(
              api: api,
              feed: c.read(),
              ecoute: c.read(),
              enregistrements: c.read(),
              store: c.read(),
              horloge: c.read(),
            );
            final feed = c.read<FeedController>();
            if (t.ecranVerrouille case final ecran?) {
              ecran
                ..edition = edition
                ..recents = () async {
                  // L'app fermée, la voiture arrive avant les articles.
                  final depart = feed.start();
                  if (feed.articles.isEmpty) await depart;
                  return feed.articles;
                };
              Voiture.brancher(ecran);
            }
            return edition;
          },
        ),
      ],
      child: const Coulisses(child: _Journal()),
    );
  }
}

/// Le papier du moment : il dépend de l'heure, des réglages du lecteur et de
/// ceux de son téléphone.
Encres encresDuMoment({
  required Reglages reglages,
  required Horloge horloge,
  required bool telephoneSombre,
  required bool contrasteEleve,
}) {
  final nuit = switch (reglages.nuit) {
    EditionDeNuit.auto => horloge.faitNuit || telephoneSombre,
    EditionDeNuit.telephone => telephoneSombre,
    EditionDeNuit.jamais => false,
    EditionDeNuit.toujours => true,
  };
  final contraste = reglages.grandConfort || contrasteEleve;
  if (nuit) return Encres.nuit(contraste: contraste);
  return contraste ? Encres.contraste() : Encres.jour(age: horloge.ageDuPapier);
}

class _Journal extends StatelessWidget {
  const _Journal();

  @override
  Widget build(BuildContext context) {
    final reglages = context.watch<Reglages>();
    final encres = encresDuMoment(
      reglages: reglages,
      horloge: context.watch<Horloge>(),
      telephoneSombre:
          MediaQuery.platformBrightnessOf(context) == Brightness.dark,
      contrasteEleve: MediaQuery.highContrastOf(context),
    );
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(encres, grandConfort: reglages.grandConfort),
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, page) {
        final media = MediaQuery.of(context);
        final icones = encres.nuit ? Brightness.light : Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: icones,
            statusBarBrightness: encres.nuit
                ? Brightness.dark
                : Brightness.light,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: icones,
          ),
          child: MediaQuery(
            data: reglages.grandConfort
                ? media.copyWith(
                    textScaler: EchelleMultipliee(
                      media.textScaler,
                      Reglages.echelleConfort,
                    ),
                  )
                : media,
            child: page!,
          ),
        );
      },
      home: reglages.accueilFait ? const HomeShell() : const AccueilScreen(),
    );
  }
}
