/* Assemble l'outil : node construire.js
   dist/loupe-wordpress.html  le bloc « HTML personnalisé » pour la page du Labo, sur une seule ligne, sans « et » doublé ;
   ../assets/loupe/loupe.html la page de l'app, qui lit aussi les captures d'écran ;
   dist/loupe-prototype.html  la même chose dans une page complète, aux couleurs du journal, pour l'essayer. */
var fs = require('fs'), d = __dirname + '/';
function lire(f) { return fs.readFileSync(d + f, 'utf8'); }
function uneLigne(s) { return s.replace(/\s*\n\s*/g, ' ').trim(); }
function insecables(s) { return s.replace(/ ([:;?!»€])/g, '&nbsp;$1').replace(/« /g, '«&nbsp;'); }
var moteur = lire('annuaire.js') + '\n' + lire('moteur.js');
/* Le nombre de domaines affiché, arrondi à la centaine du dessous. */
var nombre = Object.keys(new Function(moteur + '; return ANNUAIRE;')()).length;
var css = uneLigne(lire('style.css')), corps = insecables(uneLigne(lire('corps.html').replace('<!--NOMBRE-->', String(Math.floor(nombre / 100) * 100).replace(/(\d)(?=(\d{3})+$)/g, '$1&nbsp;'))));
var js = moteur + '\n' + lire('interface.js');
if (js.indexOf('&&') >= 0) throw new Error('« et » doublé dans le script : WordPress le casserait');
if (/(^|[^:'"\\\/])\/\/[^\n]*$/m.test(js.replace(/\/\*[\s\S]*?\*\//g, ''))) console.warn('Attention : commentaire en double barre ?');
js = "(function () { 'use strict'; " + uneLigne(js.replace(/^\s*\/\*[\s\S]*?\*\/\s*$/gm, '')) + ' })();';
new Function(js);
var bloc = '<style>' + css + '</style>' + corps + '<script>' + js + '</script>';
if (bloc.indexOf('\n') >= 0) throw new Error('le bloc doit tenir sur une ligne');
if (/\u2014/.test(bloc)) throw new Error('tiret cadratin');
if (!fs.existsSync(d + 'dist')) fs.mkdirSync(d + 'dist');
fs.writeFileSync(d + 'dist/loupe-wordpress.html', '<!-- wp:html -->\n' + bloc + '\n<!-- /wp:html -->\n');
fs.writeFileSync(d + 'dist/loupe-prototype.html', lire('cadre.html').replace('<!--OUTIL-->', function () { return '<style>\n' + lire('style.css') + '</style>\n' + corps + '<script>\n(function () { \'use strict\';\n' + moteur + '\n' + lire('interface.js') + '})();\n</script>'; }));
fs.writeFileSync(d + 'dist/moteur-ligne.js', js.slice(0, 0) + uneLigne(moteur.replace(/^\s*\/\*[\s\S]*?\*\/\s*$/gm, '')));
/* La page de l'app : mêmes textes, même moteur, polices à bord, aucun appel au réseau. */
function changer(t, a, b) { if (t.split(a).length !== 2) throw new Error('texte introuvable ou en double : ' + a); return t.split(a).join(b); }
var polices = [['Crimson Text', 600, 'CrimsonText-SemiBold'], ['Open Sans', 400, 'OpenSans-Regular'], ['Open Sans', 600, 'OpenSans-SemiBold'], ['Open Sans', 700, 'OpenSans-Bold']].map(function (f) {
  return '@font-face{font-family:"' + f[0] + '";font-weight:' + f[1] + ';src:url(data:font/woff2;base64,' + fs.readFileSync(d + 'polices/' + f[2] + '.woff2').toString('base64') + ') format("woff2")}';
}).join('\n');
var corpsApp = corps.replace(/<p class="lp-prive lp-app"[\s\S]*?<\/p>/, '');
corpsApp = changer(corpsApp, '<div id="loupe">', '<div id="loupe"><h1>Arnaque ou pas&nbsp;?</h1>');
corpsApp = changer(corpsApp, 'Rien ne quitte votre appareil.', 'Rien ne quitte cet appareil.');
corpsApp = changer(corpsApp, "L'examen se fait dans votre navigateur", "L'examen se fait sur cet appareil");
corpsApp = changer(corpsApp, 'id="lp-efface" hidden>Effacer</button>', 'id="lp-efface" hidden>Effacer</button><button class="lp-b lp-second" type="button" id="lp-capture"><svg class="lp-i" viewBox="0 0 24 24" aria-hidden="true"><path d="M4 8V5a1 1 0 0 1 1-1h3M16 4h3a1 1 0 0 1 1 1v3M20 16v3a1 1 0 0 1-1 1h-3M8 20H5a1 1 0 0 1-1-1v-3M8 10h8M8 14h5"/></svg>Lire une capture</button>');
corpsApp = corpsApp.replace(/(>[^<]*)'(?=[^<]*<)/g, '$1’').replace(/(>[^<]*)'(?=[^<]*<)/g, '$1’');
var page = '<!DOCTYPE html>\n<html lang="fr">\n<head>\n<meta charset="utf-8">\n<meta name="viewport" content="width=device-width,initial-scale=1">\n<title>La loupe anti-arnaque</title>\n<!-- Fabriqué par loupe/construire.js : ne pas modifier à la main. -->\n<style>\n' + polices + '\n' + lire('style.css') + lire('app.css') + '</style>\n</head>\n<body>\n' + corpsApp + "\n<script>\n(function () { 'use strict';\n" + moteur + '\n' + lire('interface.js') + '\n' + lire('capture.js') + '\n' + lire('app.js') + '})();\n</script>\n</body>\n</html>\n';
if (/\u2014/.test(page)) throw new Error('tiret cadratin');
if (!fs.existsSync(d + '../assets/loupe')) fs.mkdirSync(d + '../assets/loupe', { recursive: true });
fs.writeFileSync(d + '../assets/loupe/loupe.html', page);
console.log('page de l\'app : ' + Math.round(page.length / 1024) + ' Ko');
console.log('bloc WordPress : ' + Math.round(bloc.length / 1024) + ' Ko');
