/* Pour les essais : charge le moteur depuis les sources, ou depuis le fichier donné (dist/moteur-ligne.js). */
var fs = require('fs');
module.exports = function (fichier) {
  var code = fichier ? fs.readFileSync(fichier, 'utf8') : fs.readFileSync(__dirname + '/annuaire.js', 'utf8') + '\n' + fs.readFileSync(__dirname + '/moteur.js', 'utf8');
  /* SANS_CONNUS=1 : sans la longue traîne, pour mesurer les fausses alertes sur des sites que la loupe ne connaîtrait pas. */
  if (process.env.SANS_CONNUS) code = code.replace(/var CONNUS = '[^\n]*';/, "var CONNUS = '';");
  return new Function(code + '; return { analyser: analyser, base: base, lireAdresse: lireAdresse, unEcart: unEcart, imite: imite, officielle: officielle, facade: facade };')();
};
