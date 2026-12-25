# Le Bien Heureux, l'app

**L'essentiel geek, le temps d'une pause.** Application **Android et iOS** du journal [lebienheureux.be](https://lebienheureux.be), en **Flutter** (une seule base de code).

Gratuite, sans compte, sans pub. Les articles viennent directement du site WordPress via son API publique : rien à installer côté site.

## Ce qu'on y trouve

**Une édition qui se termine**
- **La pause** : 2, 5 ou 10 minutes, l'app choisit les articles qui tiennent dedans, puis elle dit que c'est fini
- L'édition du matin, de l'après-midi et du soir ; papier de jour, et une édition de nuit pour qui la choisit (éteinte au départ)
- Le journal à emporter (lecture hors ligne) et les anciens numéros

**Lire et comprendre**
- L'article s'ouvre tout de suite, on glisse vers le suivant, la taille du texte se règle
- « Vous l'aviez lu, il a changé » : les EDIT des articles déjà lus
- Les dossiers suivis, avec les épisodes déjà lus
- Le lexique : jusqu'à sept mots expliqués par article, sans quitter la page

**Écouter**
- L'édition entière ou un seul article, écran éteint compris, avec vitesse et minuterie
- La voix d'Estelle (Kyutai Pocket TTS, CC BY 4.0). Si elle n'a pas encore lu un article, la voix du téléphone prend le relais, et l'app le dit

**Agir**
- **À faire** : les dates à ne pas rater, selon les appareils de la maison
- **Secours** : que faire après une arnaque, un vol, un piratage, avec les bons numéros ; tout marche sans réseau
- **Le Labo** : nettoyer un lien ou retirer le lieu d'une photo, aussi depuis le menu Partager
- Le courrier du capybara (par e-mail) et la phrase à partager en image

**Sans rien demander**
- Pas de compte, pas de pub, aucun traceur
- Un compteur anonyme, expliqué au premier lancement et qui se coupe : combien de lecteurs, jamais lesquels (voir plus bas)
- Notifications éteintes au départ, chacune expliquée ; le téléphone les fabrique lui-même, sans serveur
- « La notification polie » : quatre widgets (la une, la pause, la prochaine date, un dossier)
- **Grand confort** : grands caractères, gros boutons, trois onglets, l'écoute en premier, le numéro d'un proche

L'app ne parle jamais d'« abonnement » : la newsletter « Le Réveil du Bien Heureux » est gratuite.

## Structure

```
lib/
├── config.dart              # adresse du site, menu, blocs de la une
├── theme.dart               # couleurs de jour et de nuit, polices, grand confort
├── telephone.dart           # ce que l'app demande au téléphone (remplacé dans les tests)
├── models/                  # articles, appareils, échéances, fiches de secours
├── services/                # API WordPress, caches, pause, lexique, liens, widgets, e-mail
├── ecoute/                  # texte à dire, enregistrements du site, voix du téléphone, lecteur
├── avis/                    # notifications : quoi, quand, et la vérification en arrière-plan
├── state/                   # réglages, une, pause, dossiers, échéances, mémoire de lecture
├── screens/                 # accueil, onglets, article, Labo, réglages…
├── util/                    # dates, EDIT, HTML, nettoyeur de liens et de photos
└── widgets/                 # manchette, tuiles, contenu des articles, barre d'écoute…
assets/donnees/              # lexique, prononciation, échéances : modifiables sans toucher au code
android/app/src/main/kotlin/ # widgets, menu Partager, e-mail
ios/UneWidget/               # widgets iOS (WidgetKit)
ios/PartagerLabo/            # « Nettoyer au Labo » dans le menu Partager
ios/Commun/                  # dossier partagé entre l'app et ses extensions
tool/ios_projet.rb           # ajoute les cibles iOS au projet Xcode (relançable sans risque)
test/                        # tests Dart (API simulée, aucun accès réseau)
android/app/src/test/        # tests Android (Robolectric)
ios/RunnerTests/             # tests du Labo en Swift, mêmes cas que test/nettoyeur_cas.json
```

## Les enregistrements

L'app lit un article avec la voix d'Estelle si un fichier audio lui est rattaché dans les médias du site, avec cette phrase dans sa description :

> Texte lu : version du 2026-12-24T05:15:54, 0 EDIT.

Si l'article a reçu un EDIT depuis, l'app laisse l'enregistrement de côté. Sans enregistrement à jour, la voix du téléphone prend le relais : « Écouter » lit toujours. Dans les réglages, le lecteur peut demander à être consulté d'abord.

## Le compteur

L'app ajoute ses propres unités à l'Umami du site (`lib/services/compteur.dart`) : même site, hôte `app.lebienheureux.be`, étiquette `app-iphone` ou `app-android`. Sans filtre, Umami donne le total site + app ; avec l'étiquette, l'app seule.

| Dans Umami | Ce que ça veut dire |
|---|---|
| Page `/2026/12/…/` | un article ouvert dans l'app, à la même adresse que sur le site |
| Page `/app/pause`, `/app/secours`… | un écran visité |
| `app-ouverte` | une ouverture (ou un retour après 30 minutes) |
| `app-semaine`, `app-mois` | un téléphone actif cette semaine, ce mois : compté une seule fois |
| `pause-finie`, `ecoute`, `partage` | une pause lue en entier, un article écouté, un partage |

Aucun identifiant ne part : c'est le téléphone qui sait s'il a déjà été compté. Les versions de développement ne comptent pas, sauf avec `--dart-define=COMPTER=true`.

## Développement

```bash
flutter pub get
dart format lib test
flutter analyze
flutter test                 # tests Dart
flutter run                  # sur un émulateur ou un téléphone branché

cd android && ./gradlew :app:testDebugUnitTest   # tests Android
```

Pour installer l'app sur un iPhone depuis Xcode, il faut une équipe de signature. Elle se note dans `ios/Flutter/Signature.xcconfig`, propre à chaque Mac et jamais versionné :

```
DEVELOPMENT_TEAM = VOTRE_EQUIPE
```

Une équipe gratuite suffit ; l'app est alors à réinstaller tous les sept jours.

## Builds

La CI GitHub Actions (`.github/workflows/build.yml`) vérifie le format, analyse le code, lance tous les tests, puis produit :

- **Android** : un `.apk` à installer directement et un `.aab` pour Google Play, plus un aperçu des widgets
- **iOS** : une build non signée de l'app et de ses extensions, et les tests Swift dans un simulateur

## Publication sur les stores

| | Google Play | App Store |
|---|---|---|
| Compte | Google Play Console (25 $ une fois) | Apple Developer Program (99 $/an) |
| Identifiant | `be.lebienheureux.lebienheureux` | `be.lebienheureux.lebienheureux` (+ `.UneWidget`, `.PartagerLabo`) |
| Signature | clé d'upload dans `android/key.properties` | certificat + profils (Xcode, signature automatique) |

`android/key.properties` et la clé `android/app/signature.p12` (jamais versionnés) :

```properties
storeFile=signature.p12
storePassword=…
keyAlias=lebienheureux
keyPassword=…
```

Sur GitHub, les deux fichiers arrivent par le secret `ANDROID_SIGNATURE` : une archive `tar.gz` en base64, avec `key.properties` et `app/signature.p12`. Sans lui, la CI signe avec une clé de passage et l'APK ne peut pas être mis à jour. La clé doit rester la même à vie : garder une copie hors du Mac.

L'identifiant ne peut plus changer après la première publication : à valider avant.

### Ce qu'il faut déclarer sur la confidentialité

- **App Store** : « Données d'utilisation, interactions avec le produit » et « Position approximative » (le pays et la ville qu'Umami déduit de l'adresse de connexion). Usage : analyse. Non liées à l'identité, aucun suivi. Même contenu que `ios/Runner/PrivacyInfo.xcprivacy`.
- **Google Play** : « Activité dans les applis, interactions » et « Position approximative », collectées, non partagées, facultatives (l'interrupteur est dans l'app), pour l'analyse. Chiffrées pendant le transfert.

## Licence

Code sous licence **MIT**, voir [`LICENSE`](LICENSE). Le nom « Le Bien Heureux », le logo capybara et les articles ne sont pas couverts par cette licence. Polices sous licence SIL OFL 1.1 (`assets/fonts/OFL-*.txt`).
