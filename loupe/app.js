/* La loupe dans l'app : le même outil que sur le site, plus les captures d'écran. L'app et la page se parlent par un seul fil, « Loupe » :
   la page demande (coller, capture, ouvrir, partager), l'app répond par loupeApp.reponse. L'app peut aussi tendre un message partagé (loupeApp.recevoir). */
var attentes = {}, numero = 0, vue = null, comparee = null, tour = 0;
function natif(quoi, plus) {
  return new Promise(function (ok) { var id = ++numero, m = { id: id, quoi: quoi }; Object.keys(plus || {}).forEach(function (k) { m[k] = plus[k]; }); attentes[id] = ok; window.Loupe.postMessage(JSON.stringify(m)); });
}
var viderSite = vider, afficherSite = afficher, avisSite = avisDe, raisonSite = raisonDe, etatSite = etat;
/* Dans le menu Partager de l'iPhone, le message est déjà là : ni « Coller », ni « Lire une capture ». */
saitColler = !window.LOUPE_PARTAGE;
vider = function () { vue = null; comparee = null; tour++; viderSite(); };
etat = function () {
  etatSite();
  /* Un message est là : les exemples et les cases à toucher s'effacent, l'avis vient tout de suite dessous. */
  document.getElementById('loupe').classList.toggle('lp-plein', !!champ.value.trim());
  tel('lp-capture').hidden = !!champ.value || !!window.LOUPE_PARTAGE;
};
coller = function () { natif('coller').then(function (x) { recevoir(x, 'Rien à coller. Copiez d’abord le message, ou choisissez une capture.'); }); };
function dire(t) { zone.innerHTML = '<div class="lp-avis"><strong>' + jolis(t) + '</strong></div>'; }

function recevoir(x, vide) {
  /* Un texte, un texte avec ses liens cachés, ou une image. */
  var html = x ? x.html || '' : '', t = x ? x.texte || '' : '';
  if (!t) if (html) t = new DOMParser().parseFromString(html, 'text/html').body.textContent;
  if (t.trim()) { vider(); champ.value = t.trim(); liens = html ? liensDuHtml(html) : []; etat(); examiner(true); return; }
  if (!x ? true : !x.image) { if (vide) dire(vide); return; }
  vider(); dire('Je lis l’image…');
  var ce = tour, img = new Image();
  img.onload = function () {
    (x.lignes ? Promise.resolve(x) : lireIci(img)).then(function (lu) {
      if (ce !== tour) return;
      vue = assembler(lu.lignes); vue.img = img;
      champ.value = vue.texte; liens = (lu.codes || []).filter(function (c) { return /^https?:/i.test(c); }).map(function (c) { return { texte: 'QR code', href: c }; });
      if (!vue.texte) if (!liens.length) { vue = null; etat(); dire('Je ne vois pas de texte dans cette image.'); return; }
      if (!vue.texte) champ.value = 'QR code';
      etat(); examiner(true);
    }).catch(function () { if (ce === tour) { vue = null; dire('Je n’arrive pas à lire cette image. Copiez le message, puis collez-le ici.'); } });
  };
  img.onerror = function () { dire('Je n’arrive pas à ouvrir cette image.'); };
  img.src = x.image;
}

/* Android : Tesseract, rangé dans l'app, lit l'image ici même. Rien n'est téléchargé. */
var moulin = null;
function lireIci(img) {
  function url(t) { return URL.createObjectURL(new Blob([t], { type: 'text/javascript' })); }
  if (!moulin) moulin = new Promise(function (ok, non) {
    var s = document.createElement('script'); s.src = window.LOUPE_LECTEUR || 'file:///android_asset/lecteur/lecteur.js'; s.onerror = non;
    s.onload = function () {
      var L = window.LECTEUR, brut = atob(L.langue), octets = new Uint8Array(brut.length), i;
      for (i = 0; i < brut.length; i++) octets[i] = brut.charCodeAt(i);
      window.Tesseract.createWorker([{ code: 'fra', data: octets }], 1, { workerPath: url(L.ouvrier), corePath: 'coeur.js', workerBlobURL: false, cacheMethod: 'none' }).then(ok, non);
      window.LECTEUR = null;
    };
    document.head.appendChild(s);
  });
  return moulin.then(function (w) {
    var c = document.createElement('canvas'), k = Math.min(1, 1400 / img.naturalWidth); c.width = Math.round(img.naturalWidth * k); c.height = Math.round(img.naturalHeight * k); c.getContext('2d').drawImage(img, 0, 0, c.width, c.height);
    return w.recognize(c, {}, { blocks: true }).then(function (r) {
      var o = [];
      (r.data.blocks || []).forEach(function (b) { b.paragraphs.forEach(function (p) { p.lines.forEach(function (l) { o.push({ t: l.text.trim(), x0: l.bbox.x0 / c.width, x1: l.bbox.x1 / c.width, y0: l.bbox.y0 / c.height, y1: l.bbox.y1 / c.height }); }); }); });
      var q = null, p = c.getContext('2d').getImageData(0, 0, c.width, c.height);
      try { q = window.jsQR(p.data, c.width, c.height); } catch (e) { q = null; }
      return { lignes: o, codes: q ? [q.data] : [] };
    });
  }, function (e) { moulin = null; throw e; });
}

function decoupe(nom) {
  /* L'adresse telle que l'image la montre, agrandie : c'est elle qu'il faut croire, pas la lecture. */
  var ou = vue ? ouEst(vue, nom) : null; if (!ou) return null;
  var L = vue.lignes.slice(ou[0], ou[1] + 1), W = vue.img.naturalWidth, H = vue.img.naturalHeight, y0 = L[0].y0, y1 = L[L.length - 1].y1, x0 = Math.min.apply(null, L.map(function (l) { return l.x0; })), x1 = Math.max.apply(null, L.map(function (l) { return l.x1; })), m = 0.25 * (L[0].y1 - L[0].y0);
  var i, t, n, a;
  if (L.length === 1) {
    /* Une longue ligne se resserre autour du nom : la place d'une lettre se calcule à peu près. */
    t = L[0].t.toLowerCase(); n = t.length; i = t.indexOf(nom.toLowerCase());
    if (i >= 0) if (n > nom.length + 14) { a = (x1 - x0) / n; x1 = Math.min(x1, x0 + a * (i + nom.length + 6)); x0 = Math.max(x0, x0 + a * (i - 6)); }
  }
  x0 = Math.max(0, x0 - 0.01); x1 = Math.min(1, x1 + 0.01); y0 = Math.max(0, y0 - m); y1 = Math.min(1, y1 + m);
  var c = document.createElement('canvas'); c.width = Math.max(1, Math.round((x1 - x0) * W)); c.height = Math.max(1, Math.round((y1 - y0) * H));
  c.getContext('2d').drawImage(vue.img, x0 * W, y0 * H, c.width, c.height, 0, 0, c.width, c.height);
  c.className = 'lp-vue'; c.setAttribute('role', 'img'); c.setAttribute('aria-label', 'L’adresse telle qu’elle est écrite dans l’image');
  return c;
}
function aComparer(r) {
  /* L'adresse visible que le lecteur a peut-être embellie. Un QR code, lui, se lit sans faute. */
  return r.domaines.filter(function (d) { return d.role === 'adresse' ? false : (d.cache ? false : !!ouEst(vue, d.base)); }).sort(function (a, b) { return !!b.off - !!a.off; })[0] || null;
}
avisDe = function (r) { if (r.compare) return 'Est-ce bien la même adresse ?'; if (r.capture) if (r.niveau < 2) if (!r.question) return 'Rien de net. Cela ne prouve rien.'; return avisSite(r); };
raisonDe = function (r) {
  if (r.compare) return 'Comparez lettre par lettre avec l’image.';
  if (r.capture) if (r.niveau < 2) if (!r.question) return r.chezLui ? 'L’adresse affichée est bien celle de ' + r.chezLui + ', mais un bouton peut mener ailleurs.' : (r.domaines.length ? raisonSite(r) : 'L’image ne montre aucune adresse. Collez plutôt le message : ses liens cachés viennent avec.');
  return raisonSite(r);
};
afficher = function (r, bouger) {
  var d = null, c;
  if (vue) if (!r.vide) {
    r.capture = 1; d = aComparer(r);
    if (comparee === false) if (d) { r.niveau = 3; r.question = ''; r.signes.unshift({ id: 'imite', p: 4, ti: d.off ? 'Une adresse se déguise en ' + d.base : 'L’adresse affichée n’est pas celle qu’on croit', po: 'Une seule lettre change, et le site appartient à quelqu’un d’autre.', ve: '' }); r.chezLui = ''; }
    if (comparee === null) if (r.niveau < 2) if (d) { r.compare = d.base; r.question = d.base; }
  }
  afficherSite(r, bouger);
  if (!r.capture) return;
  if (r.compare) {
    c = decoupe(r.compare); if (c) zone.querySelector('.lp-q').before(c);
    tel('lp-oui').onclick = function () { comparee = true; examiner(false); zone.focus({ preventScroll: true }); };
    tel('lp-non').onclick = function () { comparee = false; examiner(false); zone.focus({ preventScroll: true }); };
  } else if (r.niveau > 1) {
    d = r.domaines.slice().sort(function (x, y) { return y.niveau - x.niveau || (y.role === 'lien') - (x.role === 'lien'); })[0];
    c = d ? decoupe(d.base) : null; if (c) { zone.querySelector('.lp-l .lp-role').before(c); }
  }
};
/* Une correction à la main vaut une comparaison ; un message tout neuf n'a plus rien à voir avec l'image. */
champ.addEventListener('input', function () { if (!champ.value.trim()) vue = null; else if (vue) comparee = true; });
tel('lp-capture').onclick = function () { natif('capture').then(function (x) { recevoir(x, ''); }); };
partager = function () { var x = lettre(dernier); natif('partager', { objet: x.objet, texte: x.texte }); };
function signaler() {
  /* L'app ouvre un vrai e-mail : le message entier, et la capture en pièce jointe. */
  var x = signalement(dernier, 20000, !!vue);
  natif('signaler', { a: SAFEONWEB, objet: x.objet, texte: x.texte, image: vue ? vue.img.src : null });
}
document.addEventListener('click', function (e) {
  var a = e.target.closest ? e.target.closest('a[href]') : null, h = a ? a.getAttribute('href') : '';
  if (!a) return;
  if (a.id === 'lp-mail') { e.preventDefault(); partager(); return; }
  if (a.id === 'lp-signaler') { e.preventDefault(); signaler(); return; }
  if (/^(https|tel|mailto):/.test(h)) { e.preventDefault(); natif('ouvrir', { url: h }); }
});
window.loupeApp = {
  reponse: function (id, x) { var ok = attentes[id]; delete attentes[id]; if (ok) ok(x); },
  recevoir: function (x) { recevoir(x, 'Je ne vois rien à examiner là-dedans.'); },
  theme: function (t) {
    var s = document.documentElement.style, o = document.getElementById('loupe').style;
    Object.keys(t.encres || {}).forEach(function (k) { o.setProperty('--' + k, t.encres[k]); });
    s.background = t.encres.papier; document.documentElement.className = t.nuit ? 'nuit' : ''; document.body.style.zoom = t.echelle || 1;
  }
};
etat();
natif('pret');
