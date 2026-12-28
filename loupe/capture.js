/* Une capture d'écran, une fois lue : des lignes { t, x0, y0, x1, y1 }, en fractions de l'image, vers un texte que le moteur comprend.
   Un lecteur d'image se trompe, et il « corrige » parfois une fausse adresse en vraie : une capture ne rassure donc jamais, et l'adresse se compare à l'image. */
var JUMELLES = { 'а': 'a', 'е': 'e', 'о': 'o', 'р': 'p', 'с': 'c', 'х': 'x', 'у': 'y', 'к': 'k', 'і': 'i', 'ј': 'j', 'ѕ': 's', 'в': 'b', 'н': 'h', 'т': 't', 'м': 'm', 'А': 'A', 'В': 'B', 'Е': 'E', 'К': 'K', 'М': 'M', 'Н': 'H', 'О': 'O', 'Р': 'P', 'С': 'C', 'Т': 'T', 'Х': 'X', 'У': 'Y', 'І': 'I', 'Ѕ': 'S', 'ł': 'l' };
function propre(t) {
  /* Fautes du lecteur, pas de l'expéditeur : lettres d'un autre alphabet, « ! » pour « l », espace dans une adresse. */
  return t.replace(/[Ѐ-ӿł]/g, function (c) { return JUMELLES[c] || c; })
    .replace(/(https?) ?: ?\/ ?\/ ?/gi, '$1://').replace(/(^|[\s\/])[Ww]{2,5} ?\. ?(?=[a-z0-9])/g, '$1www.')
    .replace(/\S*[a-z0-9-]\.\S+/gi, function (m) { return m.replace(/([a-z0-9.-])[!|](?=[a-z0-9.\/-]|$)/gi, '$1l'); });
}
function enOrdre(lignes) {
  /* Un lecteur rend parfois deux morceaux pour une même ligne : on les recolle, de haut en bas puis de gauche à droite. */
  var rangs = [];
  lignes.slice().sort(function (a, b) { return a.y0 - b.y0; }).forEach(function (l) {
    var r = rangs[rangs.length - 1], commun = r ? Math.min(r.y1, l.y1) - Math.max(r.y0, l.y0) : 0;
    if (r ? commun > 0.6 * Math.min(r.y1 - r.y0, l.y1 - l.y0) : false) { r.m.push(l); r.y0 = Math.min(r.y0, l.y0); r.y1 = Math.max(r.y1, l.y1); } else rangs.push({ m: [l], y0: l.y0, y1: l.y1 });
  });
  return rangs.map(function (r) {
    r.m.sort(function (a, b) { return a.x0 - b.x0; });
    return { t: propre(r.m.map(function (l) { return l.t.trim(); }).join(' ')), x0: r.m[0].x0, x1: Math.max.apply(null, r.m.map(function (l) { return l.x1; })), y0: r.y0, y1: r.y1 };
  }).filter(function (l) { return l.t ? !(l.y0 < 0.06 ? /^\d{1,2}[:.h]\d{2}/.test(l.t) : false) : false; });
}
function assembler(brut) {
  /* Le texte, et pour chaque ligne l'endroit où elle commence. Une adresse coupée au bord continue à la ligne d'après. */
  var L = enOrdre(brut), droite = Math.max.apply(null, L.map(function (l) { return l.x1; }).concat([0])), o = '';
  L.forEach(function (l, i) {
    var fin = l.t.split(/\s+/).pop(), suite = L[i + 1], coupe = false;
    if (suite) if (/[a-z0-9]\.[a-z]|:\/\/|www\./i.test(fin)) coupe = /[-\/=?_]$/.test(fin) || (/[a-z0-9.]$/i.test(fin) ? l.x1 > droite - 0.06 : false);
    if (coupe) if (/^[A-ZÀ-Ý]/.test(suite.t)) coupe = /[-\/=?_]$/.test(fin);
    if (coupe) if (suite.y0 - l.y1 > 1.2 * (l.y1 - l.y0)) coupe = false;
    l.d = o.length; o += l.t + (coupe ? '' : '\n');
  });
  return { texte: o.trim(), lignes: L };
}
function ouEst(vue, nom) {
  /* La ou les lignes de l'image où se lit ce nom. */
  var suite = vue.lignes.map(function (l) { return l.t.toLowerCase().replace(/\s/g, ''); }), n = nom.toLowerCase(), i, j, s;
  for (i = 0; i < suite.length; i++) if (suite[i].indexOf(n) >= 0) return [i, i];
  for (i = 0; i < suite.length; i++) for (j = i + 1, s = suite[i]; j < Math.min(i + 3, suite.length); j++) { s += suite[j]; if (s.indexOf(n) >= 0) return [i, j]; }
  return null;
}
