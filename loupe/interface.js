/* La page : lit le champ, appelle le moteur, affiche. Le message collé n'est jamais inséré tel quel dans la page. */
var champ = document.getElementById('lp-texte'), zone = document.getElementById('lp-resultat'), ligneLiens = document.getElementById('lp-liens');
var bouton = document.getElementById('lp-go'), effacer = document.getElementById('lp-efface');
var cases = Array.from(document.querySelectorAll('#loupe [data-c]'));
var liens = [], connu = null, dernier = null;
var EXEMPLES = {
  colis: { t: "De : bpost <info@suivi-colis.example>\nObjet : Votre colis est en attente\n\nCher client,\n\nVotre colis n'a pas pu être livré : les frais de livraison de 1,99 € n'ont pas été réglés. Payez dans les 24 heures, sinon il sera retourné à l'expéditeur.\n\nPayer 1,99 €", l: [{ texte: 'Payer 1,99 €', href: 'https://bpost.be.suivi-colis.example/payer?id=8841' }] },
  maman: { t: "Coucou maman, mon téléphone est tombé dans l'eau, voici mon nouveau numéro. Tu peux m'écrire sur WhatsApp ? J'ai une facture urgente à payer et je n'ai plus accès à mon app bancaire.", l: [] },
  facture: { t: "Bonjour,\n\nVoici la facture de décembre, comme convenu. Nous avons changé de banque : merci de la payer sur notre nouveau numéro de compte, LT12 1000 0111 0100 1000.\n\nBien à vous,\nMarc, comptabilité", l: [] },
  vrai: { t: "De : bpost <noreply@bpost.be>\nObjet : Votre colis arrive\n\nBonjour,\n\nVotre colis sera livré ce mardi entre 9 h et 12 h. Vous pouvez le suivre sur https://track.bpost.cloud\n\nL'équipe bpost", l: [] }
};
var ICONES = {
  stop: '<path d="M8 3h8l5 5v8l-5 5H8l-5-5V8zM12 7.5v5.5M12 16.5v.1"/>',
  autre: '<circle cx="12" cy="12" r="9"/><path d="M15.5 8.5l-2 5-5 2 2-5z"/>',
  envoi: '<path d="M21 4L3 11l7 3 3 7zM10 14L21 4"/>',
  suite: '<path d="M9 5l7 7-7 7"/>'
};

function esc(s) { return String(s).replace(/[&<>"']/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]; }); }
function jolis(s) { return esc(String(s).replace(/'/g, '’')).replace(/ ([:;?!»%€])/g, '&nbsp;$1').replace(/« /g, '«&nbsp;').replace(/078 170 170/g, '078&nbsp;170&nbsp;170'); }
function icone(k) { return '<svg class="lp-i" viewBox="0 0 24 24" aria-hidden="true">' + ICONES[k] + '</svg>'; }
function tel(id) { return document.getElementById(id); }

function liensDuHtml(html) {
  /* DOMParser lit le HTML copié sans l'exécuter ni charger ses images : aucun mouchard n'est appelé. */
  var doc = new DOMParser().parseFromString(html, 'text/html');
  return Array.from(doc.querySelectorAll('a[href]')).slice(0, 200).map(function (a) { return { texte: a.textContent || '', href: a.getAttribute('href') || '' }; }).filter(function (l) { return /^https?:/i.test(l.href); });
}

/* Champ vide : un seul geste pour coller et examiner, si le navigateur le permet. */
var saitColler = navigator.clipboard ? !!(navigator.clipboard.read || navigator.clipboard.readText) : false;
function etat() {
  cases.forEach(function (x) { x.parentNode.classList.toggle('lp-coche', x.checked); });
  ligneLiens.textContent = liens.length ? (liens.length === 1 ? 'Un lien est venu avec le texte.' : liens.length + ' liens sont venus avec le texte.') : '';
  bouton.textContent = champ.value.trim() ? 'Examiner' : (saitColler ? 'Coller et examiner' : 'Examiner');
  effacer.hidden = !champ.value;
}
function lireBlob(item, type) { return item.types.indexOf(type) < 0 ? Promise.resolve('') : item.getType(type).then(function (b) { return b.text(); }); }
function coller() {
  function refus() { champ.focus(); ligneLiens.textContent = 'Collez votre message dans ce cadre, puis appuyez sur « Examiner ».'; }
  function recu(t, h) { if (!t.trim()) { refus(); return; } champ.value = t; liens = h ? liensDuHtml(h) : []; connu = null; etat(); examiner(true); }
  try {
    if (navigator.clipboard.read) navigator.clipboard.read().then(function (l) { return Promise.all([lireBlob(l[0], 'text/plain'), lireBlob(l[0], 'text/html')]); }).then(function (x) {
      var t = x[0];
      if (!t) if (x[1]) t = new DOMParser().parseFromString(x[1], 'text/html').body.textContent;
      recu(t, x[1]);
    }).catch(refus);
    else navigator.clipboard.readText().then(function (t) { recu(t, ''); }).catch(refus);
  } catch (e) { refus(); }
}

function avisDe(r) {
  if (r.niveau === 3) return 'Sans doute une arnaque.';
  if (r.niveau === 2) return "À vérifier avant d'y toucher.";
  if (r.question) return 'Connaissez-vous ce nom ?';
  return r.chezLui ? 'Rien de suspect.' : 'Rien de net. Cela ne prouve rien.';
}
function raisonDe(r) {
  /* Une seule phrase sous le verdict. */
  if (r.niveau > 1) return r.signes[0].ti + '.';
  if (r.question) return '';
  if (r.chezLui) return 'Ses liens mènent bien chez ' + r.chezLui + '.';
  if (connu) return 'Relisez ce nom lettre par lettre : « ' + connu + ' ».';
  return "Il demande un code ou de l'argent ? Vérifiez ailleurs.";
}
function aFaire(r) {
  if (r.niveau < 2) return [];
  var m = r.marques[0], s = r.signes.filter(function (x) { return x.ve; })[0];
  return [['stop', 'Ne cliquez pas, ne répondez pas.'], ['autre', m ? (m.v || ('Passez par ' + m.site + ', tapé par vous-même.')) : (s ? s.ve : 'Appelez un numéro que vous connaissez déjà.')], ['envoi', 'Transférez-le à ' + SAFEONWEB + '.']];
}
function jauge(r) {
  var angle = r.niveau === 3 ? 60 : (r.niveau === 2 ? 0 : (r.question ? -30 : -60));
  return '<svg class="lp-jauge" viewBox="0 0 200 112" aria-hidden="true"><g fill="none" stroke-width="20"><path stroke="#b9b5a9" d="M20 100A80 80 0 0 1 57.6 32.2"/><path stroke="#e0a526" d="M62 29.6A80 80 0 0 1 138 29.6"/><path stroke="#a70003" d="M142.4 32.2A80 80 0 0 1 180 100"/></g><g class="lp-aiguille" style="transform:rotate(' + angle + 'deg)"><path d="M95 100L100 34L105 100Z"/></g><circle cx="100" cy="100" r="9"/></svg>';
}
function sousLaLoupe(r) {
  /* Le message, avec ses endroits douteux numérotés. Trop long, il est resserré autour d'eux. */
  if (!r.reperes.length) return '';
  var h = '', pos = 0, long = r.texte.length > 320, marge = 60;
  function bout(a, b, debut, fin) {
    var t = r.texte.slice(a, b);
    if (long) {
      if (debut ? t.length > marge : false) t = '… ' + t.slice(t.length - marge);
      else if (fin ? t.length > marge : false) t = t.slice(0, marge) + ' …';
      else if (t.length > marge * 2) t = t.slice(0, marge) + ' … ' + t.slice(t.length - marge);
    }
    return esc(t);
  }
  r.reperes.forEach(function (x, i) {
    h += bout(pos, x.d, i === 0, false) + '<mark class="lp-m' + x.p + '">' + esc(r.texte.slice(x.d, x.f)) + '</mark>' + (x.vers ? '<span class="lp-vers">→ ' + esc(x.vers) + '</span>' : '') + '<a class="lp-no lp-m' + x.p + '" href="#lp-s' + x.n + '" data-s="' + x.n + '" aria-label="Voir le signe ' + x.n + '">' + x.n + '</a>';
    pos = x.f;
  });
  h += bout(pos, r.texte.length, false, true);
  return '<p class="lp-msg notranslate" translate="no">' + h.trim().replace(/\n{3,}/g, '\n\n') + '</p>';
}
function ligneAdresse(d) {
  var role = d.role === 'expediteur' ? 'Expéditeur' : (d.role === 'lien' ? (d.cache ? 'Lien caché' : 'Lien') : 'Adresse');
  return '<li><p class="lp-role">' + role + (d.avis ? ' : <b>' + jolis(d.avis) + '</b>' : '') + '</p><p class="lp-url notranslate' + (d.niveau > 1 ? ' lp-mal' : '') + '" translate="no">' + esc(d.avant) + '<b>' + esc(d.coeur) + '</b>' + esc(d.apres) + '</p></li>';
}
function pli(titre, dedans) { return '<div class="lp-plis"><details><summary>' + titre + '</summary>' + dedans + '</details></div>'; }

function afficher(r, bouger) {
  dernier = r;
  if (r.vide) { zone.innerHTML = '<div class="lp-avis"><strong>Collez un message, ou touchez une case.</strong></div>'; return; }
  var h, d = r.domaines, n = r.signes.length, pourquoi = raisonDe(r);
  h = '<div class="lp-avis lp-n' + r.niveau + '">' + jauge(r) + '<strong>' + jolis(avisDe(r)) + '</strong>';
  if (r.question) h += '<span class="lp-q notranslate" translate="no">' + esc(r.question) + '</span>';
  if (pourquoi) h += '<p>' + jolis(pourquoi) + '</p>';
  if (r.question) h += '<div class="lp-ouinon"><button type="button" class="lp-b" id="lp-non">Non</button><button type="button" class="lp-b lp-second" id="lp-oui">Oui</button></div>';
  h += '</div>';
  if (r.niveau > 1) h += '<ul class="lp-faire">' + aFaire(r).map(function (l) { return l[0] === 'envoi' ? '<li><a id="lp-signaler" href="' + esc(mailto(SAFEONWEB, signalement(r, 1800))) + '">' + icone('envoi') + '<span>' + jolis(l[1]) + '</span>' + icone('suite') + '</a></li>' : '<li>' + icone(l[0]) + '<span>' + jolis(l[1]) + '</span></li>'; }).join('') + '</ul>';
  /* D'abord la pire adresse ; le reste se déplie. */
  d = d.slice().sort(function (x, y) { return y.niveau - x.niveau || (y.role === 'lien') - (x.role === 'lien'); });
  if (d.length) if (!r.question) h += '<ul class="lp-l">' + ligneAdresse(d[0]) + '</ul>';
  if (!r.question) {
    if (n) h += pli(n > 1 ? 'Voir les ' + n + ' signes' : 'Voir le signe', sousLaLoupe(r) + '<div class="lp-signes">' + r.signes.map(function (s, i) {
      return '<details id="lp-s' + (i + 1) + '"><summary><span class="lp-no lp-m' + s.p + '">' + (i + 1) + '</span><span>' + jolis(s.ti) + '</span></summary><p>' + jolis(s.po) + '</p></details>';
    }).join('') + '</div>');
    if (d.length > 1) h += pli(d.length === 2 ? "Voir l'autre adresse" : 'Voir les ' + (d.length - 1) + ' autres adresses', '<ul class="lp-l">' + d.slice(1, 20).map(ligneAdresse).join('') + '</ul>');
    if (r.constats.length) h += pli('Bon à savoir', r.constats.map(function (c) { return '<p>' + jolis(c) + '</p>'; }).join(''));
    h += '<div class="lp-partage"><a class="lp-b lp-second" id="lp-mail" href="' + esc(courrier(r)) + '">' + icone('envoi') + 'Demander à un proche</a><button class="lp-b lp-second" type="button" id="lp-copier">' + LIBELLE + '</button></div>';
  }
  zone.innerHTML = h;
  if (tel('lp-copier')) tel('lp-copier').onclick = partager;
  if (tel('lp-oui')) { tel('lp-oui').onclick = function () { connu = r.question; examiner(false); zone.focus({ preventScroll: true }); }; tel('lp-non').onclick = function () { connu = false; examiner(false); zone.focus({ preventScroll: true }); }; }
  Array.from(zone.querySelectorAll('[data-s]')).forEach(function (x) { x.onclick = function (e) { e.preventDefault(); var s = tel('lp-s' + x.getAttribute('data-s')); s.open = true; s.scrollIntoView({ block: 'center', behavior: doux() }); }; });
  if (bouger) { zone.focus({ preventScroll: true }); zone.scrollIntoView({ block: 'start', behavior: doux() }); }
}
function doux() { return matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth'; }

/* Le message au proche : il doit se comprendre sans avoir jamais vu la loupe. Les adresses y sont rendues non cliquables. */
var LIBELLE = navigator.share ? 'Autre app' : 'Copier';
var PAGE = 'https://lebienheureux.be/labo/loupe-anti-arnaque/';
var ADRESSE = /^(imite|gratuite|masque|court|formulaire|heberge|assemblage|ailleurs|extension|http|detour|leurre|ip|lettres|agir|inconnu|invisible|alphabet|dmarc)$/;
function mort(s) { return s.replace(/https?:\/+/gi, '').replace(/([a-z0-9-])\.(?=[a-z0-9])/gi, '$1 . '); }
function moi(t) {
  [["Vous n'attendiez", "Je n'attendais"], ['votre banque', 'ma banque'], ['votre carte', 'ma carte'], ['votre curiosité', 'ma curiosité'], ['votre nom', 'mon nom'], ['votre banque', 'ma banque'], ['vos ', 'mes '], ['vous ', 'me ']].forEach(function (x) { t = t.split(x[0]).join(x[1]); });
  return t;
}
function lettre(r) {
  var m = r.marques[0], l = [], p = [], d = r.domaines.filter(function (x) { return x.role === 'adresse' ? false : !x.off; }).sort(function (a, b) { return b.niveau - a.niveau; })[0] || null;
  var dit = r.texte.replace(/^\W{0,3}(de|from|van|à|to|aan|objet|subject|onderwerp|date|envoyé|répondre à|reply-to|return-path)\s*:.*$/gim, ' ').replace(/\S{70,}/g, ' ').replace(/\s+/g, ' ').trim();
  l.push("J'ai reçu un message" + (m ? ' qui dit venir ' + de(m.n) : '') + '. ' + (r.niveau === 3 ? "C'est sans doute une arnaque." : (r.niveau === 2 ? "Je préfère vérifier avant d'y toucher." : "J'ai un doute.")));
  if (d) p.push((d.role === 'lien' ? 'Son lien mène à « ' : 'Il est envoyé par « ') + mort(d.base) + ' »' + (m ? ', pas chez ' + m.n : ', un nom que je ne connais pas') + '.');
  else if (r.chezLui) p.push('Ses liens mènent bien chez ' + r.chezLui + '.');
  r.signes.filter(function (s) { return s.p > 1 ? !ADRESSE.test(s.id) : false; }).slice(0, 2).forEach(function (s) { p.push(moi(s.ti) + '.'); });
  if (p.length) l.push(p.join(' '));
  if (dit) l.push('Il dit : « ' + mort(dit.length > 220 ? dit.slice(0, 220).replace(/\s\S*$/, '') + ' …' : dit) + ' »');
  l.push(r.niveau > 1 ? "Je n'y touche pas avant d'avoir un autre avis." : (d ? (m ? 'Un avis ?' : 'Ce nom dit-il quelque chose ?') : 'Un avis ?'));
  l.push('Vérifié avec la loupe anti-arnaque du Bien Heureux :\n' + PAGE);
  return { objet: 'Arnaque ou pas ? Un avis, svp', texte: l.join('\n\n') };
}
function mailto(a, t) { return 'mailto:' + a + '?subject=' + encodeURIComponent(t.objet) + '&body=' + encodeURIComponent(t.texte.replace(/\n/g, '\r\n')); }
function courrier(r) { return mailto('', lettre(r)); }
/* L'e-mail à Safeonweb, qui relève les adresses pour les faire bloquer : elles restent entières, et les liens cachés passent avant le texte. « place » : la longueur que supporte un lien mailto. */
var SAFEONWEB = 'suspect@safeonweb.be';
function signalement(r, place, piece) {
  var t = r.texte.replace(/[\uD800-\uDBFF](?![\uDC00-\uDFFF])|(^|[^\uD800-\uDBFF])[\uDC00-\uDFFF]/g, '$1').trim(), caches = [], debut, n;
  liens.forEach(function (l) { var h = l.href; if (h.length < 700) if (t.indexOf(l.href) < 0) if (caches.indexOf(h) < 0) caches.push(h); });
  function long(x) { return encodeURIComponent(x).length; }
  while (long(caches.join('\n')) > place * 0.6) caches.pop();
  debut = 'Bonjour,\n\nVoici un message suspect que j’ai reçu' + (piece ? ', avec sa capture' : '') + '.\n\n' + (caches.length ? 'Ses liens cachés :\n' + caches.join('\n') + '\n\n' : '');
  if (!t) return { objet: 'Message suspect', texte: debut.trim() };
  debut += 'Son texte :\n'; n = t.length;
  function bout() { return n < t.length ? t.slice(0, n).replace(/[\uD800-\uDBFF]$/, '') + ' …' : t; }
  while (long(debut + bout()) > place) n = Math.floor(n * 0.9);
  return { objet: 'Message suspect', texte: debut + bout() };
}
function partager() {
  var x = lettre(dernier), b = this;
  function fini(ok) { b.textContent = ok ? 'Copié' : 'La copie est bloquée ici'; setTimeout(function () { b.textContent = LIBELLE; }, 2500); }
  function copier() { try { navigator.clipboard.writeText(x.texte).then(function () { fini(true); }, function () { fini(false); }); } catch (e) { fini(false); } }
  if (navigator.share) navigator.share({ title: x.objet, text: x.texte }).catch(function (e) { if (e.name !== 'AbortError') copier(); });
  else copier();
}
function examiner(bouger) {
  var c = {};
  cases.forEach(function (x) { if (x.checked) c[x.getAttribute('data-c')] = 1; });
  if (connu) c.connu = 1;
  if (connu === false) c.inconnu = 1;
  afficher(analyser(champ.value, liens, c), bouger);
}

champ.addEventListener('paste', function (e) {
  var html = '';
  try { html = e.clipboardData.getData('text/html'); } catch (x) { html = ''; }
  if (champ.selectionEnd - champ.selectionStart >= champ.value.length) liens = [];
  if (html) liens = liens.concat(liensDuHtml(html));
});
champ.addEventListener('input', function () {
  /* Un lien caché ne survit pas au texte qui le portait. */
  function tasse(t) { return t.replace(/\s+/g, ' ').trim(); }
  var reste = tasse(champ.value), nommes = liens.filter(function (l) { return tasse(l.texte); }), gardes = nommes.filter(function (l) { return reste.indexOf(tasse(l.texte)) >= 0; });
  if (!reste ? true : (nommes.length ? !gardes.length : false)) liens = [];
  else liens = liens.filter(function (l) { return tasse(l.texte) ? gardes.indexOf(l) >= 0 : true; });
  connu = null; etat();
});
bouton.onclick = function () { if (champ.value.trim()) examiner(true); else if (saitColler) coller(); else { champ.focus(); examiner(false); } };
cases.forEach(function (x) { x.addEventListener('change', function () { etat(); if (champ.value.trim() ? true : cases.some(function (y) { return y.checked; })) examiner(false); else { zone.innerHTML = ''; dernier = null; } }); });
function vider() { champ.value = ''; liens = []; connu = null; dernier = null; zone.innerHTML = ''; cases.forEach(function (x) { x.checked = false; }); etat(); }
effacer.onclick = function () { vider(); champ.focus(); };
Array.from(document.querySelectorAll('#loupe [data-ex]')).forEach(function (b) {
  b.onclick = function () { var x = EXEMPLES[b.getAttribute('data-ex')]; vider(); champ.value = x.t; liens = x.l.slice(); etat(); examiner(true); };
});
etat();
