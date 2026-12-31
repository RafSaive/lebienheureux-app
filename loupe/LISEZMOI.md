# La loupe anti-arnaque

Un message douteux entre, un avis sort, avec l'adresse à qui il appartient vraiment et trois gestes. Le même outil sert au [Labo du site](https://lebienheureux.be/labo/loupe-anti-arnaque/) et à l'app, qui lit en plus les captures d'écran. Tout se passe dans l'appareil : rien n'est envoyé, aucun lien n'est ouvert.

## Les fichiers

- `moteur.js` : l'analyse. `interface.js`, `corps.html`, `style.css` : la page du site.
- `app.js`, `app.css`, `capture.js` : ce que l'app ajoute (le fil avec Flutter ou Swift, les captures, l'adresse agrandie à comparer).
- `domaines/` : la liste. `organismes.txt` est écrit et relu à la main (nom | domaines | noms cités ; `@ ~ =` : outil commun), `connus.txt` est la longue traîne (Wikidata et sites belges les plus visités, choisis par `choisir2.py`), `signales.txt` les noms repris par d'autres. `python3 domaines/compiler.py` en tire `annuaire.js`, à ne pas modifier à la main.
- `lecteur-android.js` : réunit Tesseract.js, le français et jsQR (tous Apache 2.0) dans `android/app/src/main/assets/lecteur/lecteur.js`. Les paquets npm à installer sont en tête du fichier.

## Modifier

1. Changer les sources, puis `node loupe/construire.js`. Il fabrique `assets/loupe/loupe.html` (l'app), `dist/loupe-wordpress.html` (le bloc du site) et `dist/loupe-prototype.html` (pour essayer).
2. `node loupe/tests.js` : aucun essai ne doit rater. `tests2.js` à `tests5.js` passent 188 messages entiers, moitié arnaques, moitié honnêtes : aucun message honnête ne doit sortir « arnaque ».
3. `essai-page.js` et `essai-app.js` ouvrent les deux pages dans Chromium (Playwright).

Le site ne se met pas à jour tout seul : remplacer le contenu de la page du Labo par `dist/loupe-wordpress.html`.

## Les règles

- Jamais « sûr », jamais de vert : quand rien n'est trouvé, la page dit que cela ne prouve rien.
- Ni fausse alerte, ni oubli grossier. Une raison, trois gestes, le reste replié.
- Un domaine n'entre dans la liste qu'après une visite (`controler.py`, `servir.py`) et une comparaison avec le titre du site (`valider.py`) : plusieurs domaines plausibles étaient morts, à vendre ou repris par d'autres.
- Un domaine de la longue traîne ne rassure que si le message vient de lui ou le nomme : un petit site se fait pirater.
- **Une capture ne rassure jamais seule.** Les lecteurs d'images corrigent les fausses adresses (`paypa1.com` lu `paypal.com`) et ne voient pas les liens cachés : la page montre l'adresse agrandie et demande de comparer.
- WordPress : un bloc sur une seule ligne, jamais l'opérateur « et » doublé dans le script (`construire.js` le vérifie).
- Les extraits du message portent `translate="no"` : Google Traduction ne les reçoit pas.

## Ce que l'app et la page se disent

La page appelle `Loupe.postMessage` avec un JSON `{id, quoi, …}` ; `quoi` vaut `pret`, `coller`, `capture`, `partager` (`objet`, `texte`), `signaler` (`a`, `objet`, `texte`, `image`) ou `ouvrir` (`url`). L'app répond par `loupeApp.reponse(id, valeur)` et peut parler la première :

- `loupeApp.recevoir({texte, html, image, lignes, codes})` : `image` est une URL `data:` ; `lignes` vient de Vision, sur iPhone (`t`, `x0`, `y0`, `x1`, `y1`, en fractions de l'image). Sans `lignes`, la page lit elle-même.
- `loupeApp.theme({nuit, echelle, encres})`.
