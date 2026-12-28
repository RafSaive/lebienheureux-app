/* Fabrique le lecteur d'image d'Android : node loupe/lecteur-android.js
   Tesseract.js (Apache 2.0) et son français, et jsQR (Apache 2.0) pour les QR codes, réunis dans un seul fichier que la page charge depuis l'app. Rien ne vient d'Internet.
   Sur iPhone, c'est la lecture d'Apple qui sert (ios/Commun/LectureImage.swift).
   Au préalable, dans un dossier vide : npm i tesseract.js@7.0.0 @tesseract.js-data/fra@1.0.0 jsqr@1.4.0 ; donner ce dossier en argument. */
var fs = require('fs'), path = require('path'), m = path.resolve(process.argv[2], 'node_modules');
function lire(f, e) { return fs.readFileSync(path.join(m, f), e); }
var sortie = path.join(__dirname, '../android/app/src/main/assets/lecteur');
fs.mkdirSync(sortie, { recursive: true });
/* Tesseract.js 7.0.0 donne au moteur le contenu de la langue au lieu de son nom quand on la lui tend toute prête. */
var ouvrier = lire('tesseract.js/dist/worker.min.js', 'utf8').replace(/\n\/\/# sourceMappingURL.*/, ''), faute = 'return"string"==typeof t?t:t.data})).join("+")';
if (ouvrier.split(faute).length !== 2) throw new Error('la faute de Tesseract.js a changé : relire initialize()');
ouvrier = ouvrier.replace(faute, 'return"string"==typeof t?t:t.code})).join("+")');
fs.writeFileSync(path.join(sortie, 'lecteur.js'),
  '/* Tesseract.js 7.0.0 et tesseract.js-core, Apache 2.0, https://github.com/naptha/tesseract.js ; français de tessdata, Apache 2.0 ; jsQR 1.4.0, Apache 2.0, https://github.com/cozmo/jsQR. Fabriqué par loupe/lecteur-android.js. */\n' +
  lire('tesseract.js/dist/tesseract.min.js', 'utf8').replace(/\n\/\/# sourceMappingURL.*/, '') + '\n' + lire('jsqr/dist/jsQR.js', 'utf8') + '\n' +
  'window.LECTEUR = ' + JSON.stringify({
    /* Le moteur devant son ouvrier, en un seul texte : une page ouverte comme un fichier n'a pas le droit d'en charger un second. */
    ouvrier: lire('tesseract.js-core/tesseract-core-simd-lstm.wasm.js', 'utf8') + '\n' + ouvrier,
    langue: lire('@tesseract.js-data/fra/4.0.0_best_int/fra.traineddata.gz').toString('base64')
  }) + ';\n');
console.log(Math.round(fs.statSync(path.join(sortie, 'lecteur.js')).size / 1024) + ' Ko');
