/* La loupe anti-arnaque du Labo : le moteur d'analyse.
   Aucun accès au réseau, aucun stockage : une fonction qui lit un texte et rend des constats.
   Deux contraintes de WordPress à garder : jamais l'opérateur « et » doublé (il devient &#038;&#038;),
   et des commentaires en bloc seulement, car le tout est mis sur une seule ligne. */

/* n : nom affiché ; t : mots cherchés dans le message (minuscules, sans accents) ; T : idem, mais majuscules respectées ;
   d : mots cherchés dans une adresse ; seul : le mot doit être isolé, car il est court ou courant ;
   o : domaines officiels, le premier est celui que nous conseillons ; ch : début d'un lien officiel chez un prestataire ; v : vérification propre à la marque. */
var MARQUES = [
  { n: 'bpost', t: /\bbpost\b/, d: ['bpost'], o: ['bpost.be', 'bpost.cloud'], ch: 'public-eur.mkt.dynamics.com/api/orgs/bc7e9d15', v: "Suivez votre colis dans l'app My bpost." },
  { n: 'le SPF Finances', t: /spf finances|fod financien|my ?minfin|tax-on-web|ministere des finances/, d: ['minfin', 'spffinances', 'taxonweb', 'fodfinancien'], o: ['myminfin.be', 'minfin.fed.be', 'minfin.fgov.be', 'belgium.be'], v: 'Regardez sur myminfin.be, tapé par vous-même.' },
  { n: 'My eBox', t: /\b(my ?)?e-?box\b/, d: ['myebox', '=ebox'], o: ['myebox.be', 'belgium.be', 'fgov.be'], v: 'Regardez sur myebox.be, tapé par vous-même.' },
  { n: 'Just-on-web', t: /just-?on-?web|amendes? routieres?|spf justice/, d: ['justonweb'], o: ['justonweb.be', 'just.fgov.be', 'belgium.be'], v: "Regardez sur justonweb.be, tapé par vous-même." },
  { n: 'la police', t: /police federale|police judiciaire|\beuropol\b|\binterpol\b/, d: ['europol', 'interpol'], o: ['police.be', 'politie.be', 'police-on-web.be', 'policeonweb.be', 'europa.eu', 'interpol.int'], v: "Appelez votre zone de police : le numéro est sur police.be." },
  { n: 'mypension', t: /\bmypension\b|service federal des pensions/, d: ['mypension'], o: ['mypension.be', 'sfpd.fgov.be', 'belgium.be'] },
  { n: "l'INAMI", t: /\binami\b/, d: ['inami'], o: ['inami.fgov.be', 'riziv.fgov.be', 'belgium.be'] },
  { n: "l'ONSS", t: /\bonss\b|office national de securite sociale/, d: ['onss'], o: ['onss.be', 'socialsecurity.be', 'fgov.be', 'belgium.be'] },
  { n: 'ORES', T: /\bORES\b/, d: ['ores'], seul: 1, o: ['ores.be'] },
  { n: 'la SWDE', t: /\bswde\b/, d: ['swde'], o: ['swde.be'] },
  { n: 'itsme', t: /\bitsme\b/, d: ['itsme'], o: ['itsme-id.com'], v: "Ouvrez l'app itsme vous-même." },
  { n: 'Safeonweb', t: /\bsafeonweb\b/, d: ['safeonweb'], o: ['safeonweb.be', 'belgium.be'] },
  { n: 'Card Stop', t: /\bcard ?stop\b/, d: ['cardstop'], o: ['cardstop.be'], v: "Card Stop n'appelle jamais. Son vrai numéro : 078 170 170." },
  { n: 'Fraudstop', t: /\bfraudstop\b/, d: ['fraudstop'], o: ['fraudstop.be'], v: "Fraudstop n'appelle jamais. Son vrai numéro : 078 170 170." },
  { n: 'Payconiq', t: /\bpayconiq\b/, d: ['payconiq'], o: ['payconiq.be', 'payconiq.com', 'payconiq.eu', 'payconiq.lu', 'bancontact.com', 'wero-wallet.eu'] },
  { n: 'Wero', T: /\bWero\b/, d: ['wero'], seul: 1, o: ['wero-wallet.eu', 'payconiq.be', 'payconiq.com', 'bancontact.com'] },
  { n: 'Bancontact', t: /\bbancontact\b/, d: ['bancontact'], o: ['bancontact.com', 'bancontact.be', 'bancontactpayconiq.com', 'payconiq.be', 'payconiq.com'] },
  { n: 'Belfius', t: /\bbelfius\b/, d: ['belfius'], o: ['belfius.be', 'belfius.com'] },
  { n: 'BNP Paribas Fortis', t: /\bbnp ?paribas\b/, d: ['bnpparibas', 'paribas', 'bnpfortis', 'fortisbnp', 'easybanking', '=bnp', '~fortis'], o: ['bnpparibasfortis.be', 'bnpparibasfortis.com', 'bnpparibas.com'] },
  { n: 'ING', T: /\bING\b/, d: ['ing'], seul: 1, o: ['ing.be', 'ing.com'] },
  { n: 'KBC', t: /\bkbc\b/, d: ['kbc'], seul: 1, o: ['kbc.be', 'kbcmail.be', 'mail-kbc.be', 'kbcam.be', 'kbcbrussels.be', 'kbclive.be', 'kbc.com'] },
  { n: 'CBC', T: /\bCBC\b/, d: ['cbc'], seul: 1, o: ['cbc.be', 'kbc.be'] },
  { n: 'Argenta', t: /\bargenta\b/, d: ['argenta'], o: ['argenta.be'] },
  { n: 'Crelan', t: /\bcrelan\b/, d: ['crelan'], o: ['crelan.be'] },
  { n: 'Beobank', t: /\bbeobank\b/, d: ['beobank'], o: ['beobank.be'] },
  { n: 'Keytrade', t: /\bkeytrade\b/, d: ['keytrade'], o: ['keytradebank.be'] },
  { n: 'Proximus', t: /\bproximus\b/, d: ['proximus'], o: ['proximus.be', 'proximus.com', 'myproximus.be', 'belgacom.be'] },
  { n: 'DIGI', T: /\b(My)?DIGI\b|\bDigi (Belgium|Belgique|Mobile?)\b/, d: ['~digi'], o: ['digi-belgium.be'] },
  { n: 'Orange', T: /\bOrange\b/, d: ['orange'], seul: 1, courant: 1, o: ['orange.be', 'orange.com', 'orange.fr'] },
  { n: 'VOO', T: /\bVOO\b/, d: ['voo'], seul: 1, o: ['voo.be', 'myvoo.be'] },
  { n: 'Telenet', t: /\btelenet\b/, d: ['telenet'], o: ['telenet.be'] },
  { n: 'ENGIE', t: /\bengie\b/, d: ['engie'], seul: 1, o: ['engie.be', 'engie.com', 'engie.fr'] },
  { n: 'Luminus', t: /\bluminus\b/, d: ['luminus'], o: ['luminus.be', 'edfluminus.be'] },
  { n: 'TotalEnergies', t: /\btotal ?energies\b/, d: ['totalenergies'], o: ['totalenergies.be', 'totalenergies.com', 'totalenergies.fr'] },
  { n: 'Solidaris', t: /\bsolidaris\b/, d: ['solidaris'], o: ['solidaris-wallonie.be', 'solidaris.be', 'solidaris-brabant.be', 'solidaris-vlaanderen.be', 'mutsoc.be', 'fmsb.be', 'institut-solidaris.be', 'mavieenplus.be', 'aucoeurdelasante.be'] },
  { n: 'la Mutualité chrétienne', t: /mutualite chretienne|christelijke mutualiteit/, d: ['mutualitechretienne'], o: ['mc.be', 'cm.be'] },
  { n: 'Partenamut', t: /\bpartenamut\b/, d: ['partenamut'], o: ['partenamut.be', 'omnimut.be'] },
  { n: 'PostNL', t: /\bpostnl\b/, d: ['postnl'], o: ['postnl.be', 'postnl.nl', 'postnl.com'] },
  { n: 'DHL', t: /\bdhl\b/, d: ['dhl'], seul: 1, o: ['dhl.com', 'dhl.be', 'dpdhl.com', 'dhl-news.com', 'dhl.de', 'dhl.fr', 'dhlecommerce.be', 'dhlparcel.be', 'dhlexpress.be'] },
  { n: 'DPD', t: /\bdpd\b/, d: ['dpd'], seul: 1, o: ['dpd.com', 'dpd.be', 'dpdgroup.com'] },
  { n: 'GLS', T: /\bGLS\b/, d: ['gls'], seul: 1, o: ['gls-group.com', 'gls-group.eu'] },
  { n: 'Mondial Relay', t: /\bmondial ?relay\b/, d: ['mondialrelay'], o: ['mondialrelay.be', 'mondialrelay.fr', 'mondialrelay.com'] },
  { n: 'la SNCB', t: /\b(sncb|nmbs)\b/, d: ['sncb', 'nmbs', 'belgiantrain', 'belgianrail'], o: ['belgiantrain.be', 'belgianrail.be', 'b-rail.be', 'sncb.be', 'nmbs.be', 'b-europe.com', 'sncb-international.com'] },
  { n: 'Amazon', t: /\bamazon\b/, d: ['amazon'], o: ['amazon.com.be', 'amazon.com', 'amazon.fr', 'amazon.de', 'amazon.nl', 'amazon.co.uk', 'amazon.es', 'amazon.it', 'amazon.be', 'amazon.eu', 'amzn.to', 'amzn.eu', 'amazonpay.com', 'primevideo.com', 'primevideo.be'] },
  { n: 'PayPal', t: /\bpaypal\b/, d: ['paypal'], o: ['paypal.com', 'paypal.be'] },
  { n: 'Spotify', t: /\bspotify\b/, d: ['spotify'], o: ['spotify.com', 'spotify.be', 'spoti.fi'] },
  { n: 'Ethias', t: /\bethias\b/, d: ['ethias'], o: ['ethias.be'] },
  { n: 'Colruyt', t: /\bcolruyt\b/, d: ['colruyt'], o: ['colruyt.be', 'colruytgroup.com', 'collectandgo.be'] },
  { n: 'Delhaize', t: /\bdelhaize\b/, d: ['delhaize'], o: ['delhaize.be'] },
  { n: 'Lidl', t: /\blidl\b/, d: ['lidl'], o: ['lidl.be', 'lidl.com'] },
  { n: 'Brussels Airlines', t: /\bbrussels ?airlines\b/, d: ['brusselsairlines'], o: ['brusselsairlines.com'] },
  { n: 'Netflix', t: /\bnetflix\b/, d: ['netflix'], o: ['netflix.com', 'netflix.be', 'netflix.net'] },
  { n: 'Apple', T: /\bApple\b|\biCloud\b/, d: ['apple', 'icloud'], seul: 1, o: ['apple.com', 'icloud.com', 'apple.co', 'appleid.com', 'itunes.com'] },
  { n: 'Microsoft', t: /\bmicrosoft\b|\boffice ?365\b/, d: ['microsoft', 'office365'], o: ['microsoft.com', 'microsoftonline.com', 'office.com', 'office365.com', 'outlook.com', 'live.com', 'microsoft.be', 'aka.ms', 'msft.it', 'skype.com', 'onedrive.com'] },
  { n: 'Google', T: /\bGoogle\b|\bGmail\b/, d: ['google', 'gmail'], o: ['google.com', 'google.be', 'google.fr', 'google.eu', 'youtube.com', 'youtu.be', 'g.co', 'goo.gle', 'gmail.com', 'googlemail.com'] },
  { n: 'Meta', T: /\bFacebook\b|\bInstagram\b|\bWhatsApp\b/, d: ['facebook', 'instagram', 'whatsapp'], discret: 1, o: ['facebook.com', 'facebookmail.com', 'instagram.com', 'whatsapp.com', 'meta.com', 'fb.com', 'fb.me', 'messenger.com', 'm.me', 'ig.me', 'threads.com', 'threads.net'] },
  { n: 'Vinted', t: /\bvinted\b/, d: ['vinted'], o: ['vinted.be', 'vinted.fr', 'vinted.com', 'vinted.nl'] },
  { n: '2ememain', t: /\b2(eme|e)main\b|\b2dehands\b/, d: ['2ememain', '2dehands'], o: ['2ememain.be', '2dehands.be', '2emain.be', '2dehands.com'] },
  { n: 'Booking.com', t: /\bbooking\.com\b/, d: ['booking'], seul: 1, courant: 1, o: ['booking.com', 'booking.be'] }
];

/* L'annuaire (annuaire.js) complète les marques ci-dessus.
   ORGANISMES : « Nom|domaines|mots », où « =mot » doit être isolé dans une adresse, « ~mot » est isolé et courant,
   « @ » se reconnaît aussi dans le message, « outil » désigne un service dont n'importe qui peut se servir.
   CONNUS : « Nom|domaines », les communes, hôpitaux, écoles, associations et entreprises, sans mots à surveiller. */
var ANNUAIRE = Object.create(null);
function classer(m) {
  m.mots = (m.d || []).map(function (x) { var c = x.charAt(0), k = c === '=' ? 1 : (c === '~' ? 2 : 0); return { w: k ? x.slice(1) : x, seul: k ? 1 : (m.seul || 0), courant: k === 2 ? 1 : (m.courant || 0) }; });
  m.o.forEach(function (d) { ANNUAIRE[d] = ANNUAIRE[d] || []; if (m.commun) ANNUAIRE[d].unshift(m); else ANNUAIRE[d].push(m); });
}
MARQUES.forEach(classer);
ORGANISMES.split(';').forEach(function (l) {
  var c = l.split('|'), mots = c[2] ? c[2].split(' ') : [], m = { n: c[0], o: c[1].split(' ') };
  m.d = mots.filter(function (x) { return ['@', 'outil', 'commun'].indexOf(x) < 0; });
  if (mots.indexOf('outil') >= 0) m.outil = 1;
  if (mots.indexOf('commun') >= 0) m.commun = 1;
  if (mots.indexOf('@') >= 0) {
    var nom = c[0].replace(/^(la |le |les |l')/, '').replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    if (/~/.test(c[2])) m.T = new RegExp('(^|[^A-Za-z0-9])' + nom + '(?![A-Za-z0-9])');
    else m.t = new RegExp('(^|[^a-z0-9])' + sans(nom).replace(/ /g, ' ?') + '(?![a-z0-9])');
  }
  MARQUES.push(m); classer(m);
});
CONNUS.split(';').forEach(function (l) { var c = l.split('|'); if (c[1]) c[1].split(' ').forEach(function (d) { if (d.indexOf('.') < 0) d += '.be'; if (!ANNUAIRE[d]) ANNUAIRE[d] = [{ n: c[0] || d, anonyme: c[0] ? 0 : 1, o: [d], long: 1, mots: [] }]; }); });

var SUFFIXES = /\.(co|org|gov|ac|me)\.uk$|\.(ru|us|uk|eu|de|br|cn|jpn|za|se|gb|hu|no|qc|sa|uy)\.com$|\.(uk|gb|se|jp)\.net$|\.(com|net|org|gov|edu|co|ac)\.[a-z]{2}$|\.(asso|gouv)\.fr$/;
var HEBERGEURS = ['web.app', 'firebaseapp.com', 'pages.dev', 'workers.dev', 'r2.dev', 'vercel.app', 'netlify.app', 'github.io', 'gitlab.io', 'onrender.com', 'herokuapp.com', 'glitch.me', 'weebly.com', 'weeblysite.com', 'wixsite.com', 'wixstudio.com', 'webflow.io', 'framer.app', 'framer.website', 'blogspot.com', 'wordpress.com', 'godaddysites.com', 'square.site', 'myshopify.com', 'webnode.be', 'webnode.fr', 'webnode.page', 'jimdosite.com', 'mystrikingly.com', 'carrd.co', 'notion.site', 'replit.app', 'lovable.app', 'surge.sh', 'azurewebsites.net', 'windows.net', 'amazonaws.com', 'cloudfront.net', 'ngrok.io', 'ngrok-free.app', 'trycloudflare.com', 'duckdns.org', 'odoo.com', 'canva.site', 'webador.be', 'webador.fr', 'jouwweb.be', 'e-monsite.com', 'over-blog.com', 'site123.me', 'tumblr.com', 'bubbleapps.io', 'softr.app', 'gitbook.io', '000webhostapp.com', 'rf.gd', 'infinityfreeapp.com', 'base44.app', 'hostingersite.com', 'mybluehost.me', 'temporary.site', 'plesk.page', 'cprapid.com', 'run.app', 'appspot.com', 'azurestaticapps.net', 'azurefd.net', 'storage.googleapis.com', 'digitaloceanspaces.com', 'ondigitalocean.app', 'backblazeb2.com', 'oraclecloud.com', 'amplifyapp.com', 'fly.dev', 'deno.dev', 'ipfs.io', 'dweb.link', 'ddns.net', 'users.telenet.be', 'users.skynet.be', 'home.scarlet.be', 'myqnapcloud.com', 'hosting.ovh.net', 'myvnc.com', 'repl.co', 'webcindario.com', 'epizy.com', 'sytes.net', 'serveusers.com', 'temporary.link', 'b-cdn.net', 'lima-city.de', 'yolasite.com', 'linkpc.net', 'hopto.org', 'zapto.org', 'no-ip.org', 'access.telenet.be', 'nip.io', 'sslip.io', 'teachable.com', 'bitbucket.io', 'translate.goog'];
var RACCOURCIS = ['bit.ly', 'tinyurl.com', 't.co', 'goo.gl', 'ow.ly', 'buff.ly', 'is.gd', 'v.gd', 'cutt.ly', 'rb.gy', 'rebrand.ly', 'shorturl.at', 't.ly', 'tiny.cc', 's.id', 'qrco.de', 'lnkd.in', 'shorter.me', 'urlz.fr', 'linktr.ee', 'tiny.one', 'lnk.to', 'clck.ru', 'u.to', 'x.gd', 'urlr.me', 'me-qr.com', 'qr.codes', 'qr.link', 'dub.sh', 'short.gy', 'kutt.it', 'vk.cc', 'tr.ee', 'bio.link', 'beacons.ai', 'taplink.cc', 'shorturl.asia', 'surl.li', 'bitly.ws', 'l.ead.me', 'n9.cl', 'rebrandly.com', 'lnkfi.re'];
var FORMULAIRES = ['docs.google.com', 'forms.gle', 'forms.office.com', 'sites.google.com', 'typeform.com', 'jotform.com', 'tally.so', 'forms.app'];
var RELAIS = ['list-manage.com', 'mailchi.mp', 'sendgrid.net', 'mjt.lu', 'mailjet.com', 'sendibm1.com', 'sendibt2.com', 'sendibt3.com', 'brevo.com', 'hubspotlinks.com', 'mkt.dynamics.com', 'exct.net', 'exacttarget.com', 'emarsys.net', 'mlsend.com', 'createsend.com', 'awstrack.me', 'customeriomail.com', 'klclick.com'];
var MESSAGERIES = /^(gmail\.com|googlemail\.com|(outlook|hotmail|live|msn|yahoo|gmx|ymail)\.[a-z.]+|icloud\.com|me\.com|mac\.com|proton\.me|protonmail\.com|mail\.com|mail\.ru|laposte\.net|orange\.fr|wanadoo\.fr|free\.fr|sfr\.fr|skynet\.be|proximus\.be|belgacom\.net|telenet\.be|voo\.be|scarlet\.be|base\.be|tvcablenet\.be|zoho\.com|aol\.com|tutanota\.com|tuta\.io)$/;
var EXTENSIONS_RARES = /\.(top|xyz|icu|click|cfd|sbs|rest|cam|buzz|monster|quest|bond|cyou|shop|store|online|site|website|live|life|world|today|space|fun|vip|club|work|support|help|center|link|lol|ru|cn|su|tk|ml|ga|cf|gq|pw|cc)$/;
var PASSEPARTOUT = /^(a?|acces|access|account|activation|admin|aide|amende|annulation|app|appeal|appel|assistance|be|belgie|belgique|belgium|bezorging|billing|carte|centre|check|client|clients|cloud|colis|compte|confirm|confirmation|connexion|contact|cotisations?|customer|delivery|demande|doc|document|documents|dossier|dossiers|energie|en|espace|eu|expired|facture|factures|formulaire|gestion|guest|help|id|identification|identity|info|infos|kaart|klant|la|le|levering|lez|lien|ligne|link|livraison|livraisons|login|ma|mail|maj|messages?|mijn|mise|mon|msg|mutuelle|mutualite|my|nieuwe|notification|nouveau|nouvelle|offre|online|pakket|paiement|paiements|parcel|partage|pay|payer|payment|pension|plateforme|plus|portail|portal|prime|primes|reactivation|recouvrement|refund|remboursement|remboursements|renouvellement|reservation|retour|sante|secure|securise|security|securite|service|services|signin|suivi|support|taxe|track|tracking|update|user|validation|verif|verification|verifier|verify|voice|votre|web)$/;
var EXTENSIONS_NUES = 'be|com|net|org|eu|fr|nl|de|lu|ch|uk|co|io|me|info|biz|app|dev|page|top|xyz|icu|click|cfd|sbs|rest|cam|buzz|shop|store|online|site|website|live|life|world|today|space|fun|vip|club|work|support|help|center|link|lol|ru|cn|su|tk|ml|ga|cf|gq|pw|cc|cloud|tech|pro|ly|gl|gy|id|example|brussels|vlaanderen';
var PAYS = { FR: 'France', DE: 'Allemagne', NL: 'Pays-Bas', LU: 'Luxembourg', LT: 'Lituanie', ES: 'Espagne', PT: 'Portugal', IT: 'Italie', IE: 'Irlande', GB: 'Royaume-Uni', PL: 'Pologne', RO: 'Roumanie', BG: 'Bulgarie', CY: 'Chypre', MT: 'Malte', EE: 'Estonie', LV: 'Lettonie', CH: 'Suisse', AT: 'Autriche', CZ: 'Tchéquie', SK: 'Slovaquie', HU: 'Hongrie', GR: 'Grèce', HR: 'Croatie', SI: 'Slovénie', FI: 'Finlande', SE: 'Suède', DK: 'Danemark', NO: 'Norvège' };
var JUMEAUX = { 'а': 'a', 'е': 'e', 'о': 'o', 'р': 'p', 'с': 'c', 'х': 'x', 'у': 'y', 'і': 'i', 'ѕ': 's', 'ԁ': 'd', 'ɡ': 'g', 'к': 'k', 'м': 'm', 'т': 't', 'в': 'b', 'н': 'h', 'ο': 'o', 'α': 'a', 'ν': 'v', 'ι': 'i', 'τ': 't', 'κ': 'k', 'ρ': 'p', 'υ': 'u', 'ı': 'i', 'ł': 'l' };

function de(n) {
  /* « de le SPF Finances » s'écrit « du SPF Finances ». */
  if (/^le /.test(n)) return 'du ' + n.slice(3);
  if (/^les /.test(n)) return 'des ' + n.slice(4);
  return (/^[aeiouéèêâîôAEIOUÉÈÊÂÎÔ]/.test(n) ? "d'" : 'de ') + n;
}
function finit(s, fin) { return s.slice(-fin.length) === fin; }
function chez(hote, liste) { return liste.some(function (d) { return hote === d ? true : finit(hote, '.' + d); }); }
function sans(s) {
  /* Minuscules sans accents, longueur inchangée : les positions restent celles du texte d'origine. */
  return s.replace(/[\u00a0\u202f\u2009]/g, ' ').replace(/[\u2018\u2019\u02bc]/g, "'").replace(/[\u2010-\u2015]/g, '-').replace(/[^\x00-\x7f]/g, function (c) { return c.normalize('NFD').charAt(0); }).toLowerCase();
}

function base(hote) {
  /* Le nom que quelqu'un a réellement réservé : ce qui précède l'extension, et l'extension. */
  var i, m;
  if (/^\d+(\.\d+){3}$/.test(hote)) return hote;
  for (i = 0; i < HEBERGEURS.length; i++) {
    if (finit(hote, '.' + HEBERGEURS[i])) return hote.slice(0, -HEBERGEURS[i].length - 1).split('.').pop() + '.' + HEBERGEURS[i];
  }
  m = hote.match(/\.(blogspot|cloudns)\.[a-z.]{2,6}$/) || hote.match(SUFFIXES);
  var fin = m ? m[0] : '.' + hote.split('.').pop();
  var reste = hote.slice(0, -fin.length).split('.').pop();
  return reste ? reste + fin : hote;
}

function lireAdresse(brut) {
  /* Découpe un lien comme le fait un navigateur. « \ » y vaut « / », et ce qui précède « @ » n'est qu'un leurre. */
  var s = String(brut).trim().replace(/\\/g, '/').replace(/^[<(["']+/, '').replace(/[>)\]"'.,;:!?…»]+$/, '');
  var m = s.match(/^(?:(https?):\/+)?(?:([^\/?#]*)@)?([^\/?#:]+)(?::(\d+))?([\/?#].*)?$/i);
  if (!m) return null;
  var montre = m[3].toLowerCase().replace(/\.$/, ''), hote = montre;
  try { hote = new URL('http://' + montre).hostname; } catch (e) { return null; }
  if (hote.indexOf('.') < 0) return null;
  return { brut: s, schema: (m[1] || '').toLowerCase(), leurre: m[2] || '', hote: hote, montre: montre, port: m[4] || '', reste: m[5] || '' };
}

function detour(a) {
  /* Certains liens n'ouvrent que la porte d'un autre : Google, Facebook, la protection d'Outlook. */
  var cles = null, u, i, v;
  if (/(^|\.)safelinks\.protection\.outlook\.com$/.test(a.hote)) cles = ['url'];
  else if (/(^|\.)google\.[a-z.]+$/.test(a.hote) ? /^\/url\?/.test(a.reste) : false) cles = ['q', 'url'];
  else if (/^lm?\.(facebook|instagram)\.com$/.test(a.hote)) cles = ['u'];
  else if (/(^|\.)youtube\.com$/.test(a.hote) ? /^\/redirect\?/.test(a.reste) : false) cles = ['q'];
  if (!cles) return null;
  try { u = new URL('https://' + a.hote + a.reste); } catch (e) { return null; }
  for (i = 0; i < cles.length; i++) { v = u.searchParams.get(cles[i]); if (v ? /^https?:/i.test(v) : false) return lireAdresse(v); }
  return null;
}

function deguise(s) {
  return s.replace(/[^\x00-\x7f]/g, function (c) { return JUMEAUX[c] || c.normalize('NFD').charAt(0); }).replace(/0/g, 'o').replace(/1/g, 'l').replace(/3/g, 'e').replace(/5/g, 's').replace(/rn/g, 'm').replace(/vv/g, 'w');
}
function unEcart(a, b) {
  /* Vrai si une seule lettre ajoutée, ôtée ou changée, ou deux voisines inversées, séparent les deux mots. */
  if (a === b) return false;
  if (Math.abs(a.length - b.length) > 1) return false;
  var i = 0, x = a.length, y = b.length;
  while (i < x ? a[i] === b[i] : false) i++;
  while ((x > i ? y > i : false) ? a[x - 1] === b[y - 1] : false) { x--; y--; }
  if (x - i <= 1 ? y - i <= 1 : false) return true;
  return x - i === 2 ? (y - i === 2 ? (a[i] === b[i + 1] ? a[i + 1] === b[i] : false) : false) : false;
}

function officielle(hote, reste) {
  /* Le propriétaire d'un domaine de l'annuaire, sous-domaines compris. */
  var p = hote.split('.'), i, m;
  for (i = 0; i < p.length - 1; i++) { m = ANNUAIRE[p.slice(i).join('.')]; if (m) return m[0]; }
  return MARQUES.filter(function (x) { return x.ch ? (hote + (reste || '')).indexOf(x.ch) === 0 : false; })[0] || null;
}
function facade(a, off) {
  /* « bpost.be.suivi.top », « kbc.be-client.net » : un domaine connu sert de décor devant le vrai. */
  var h = a.montre, b = base(a.hote), limite = h.length - b.length, i, j, d, m, bornes = [0];
  for (i = 0; i < h.length; i++) if (/[.-]/.test(h[i])) bornes.push(i + 1);
  for (i = 0; i < bornes.length; i++) for (j = i + 1; j < bornes.length; j++) {
    d = h.slice(bornes[i], bornes[j] - 1);
    if (d.indexOf('.') < 0) continue;
    m = ANNUAIRE[d];
    if (!m) continue;
    if (off) if (m.indexOf(off) >= 0 ? true : chez(a.hote, m[0].o)) continue;
    /* « asus.com.tw » : la filiale d'un autre pays, pas un décor. */
    if (bornes[i] >= limite) return { m: m[0], genre: 'jumeau', p: PARTOUT.test(b) ? 1 : 2, vu: d };
    return { m: m[0], genre: 'facade', p: 4, vu: d };
  }
  return null;
}
/* Des noms à une lettre d'un mot courant (« finance », « billet », « secure ») : pas de recherche de faute de frappe. */
var VOISINS = /^(binance|klarna|leforem|securex|billit|biddit|liantis|wallonie|europol|vivium|mollie|partena|sibelga|acerta|allianz|santander|pluxee|amazon|discord|norton|roblox)$/;
/* Des mots ordinaires qui contiennent un nom de marque. */
var INNOCENTS = /revolution|amazones?(?=[^s]|$)|partenaires?|partenariats?|megaphone|appleby|pineapple/g;
/* Ces groupes tiennent une adresse par pays : « google.pt » n'a rien d'une imitation. */
var PARTOUT = /^(google|amazon|ebay|tripadvisor|expedia|airbnb|ticketmaster|samsung|ikea|vinted|zalando|decathlon|carrefour|microsoft|adidas|hp|lidl|aldi|asus|bosch|ing|allianz|axa|santander)\.(com?\.)?(?!tk|ml|ga|cf|gq|cc|ws|pw|me|io|to|co$|ru|su)[a-z]{2}$/;
var GUICHET = /^(app|acces|account|activation|appeal|assistance|billing|client|clients|colis|compte|confirm|confirmation|connexion|document|facture|identification|livraison|login|maj|online|paiement|pay|payer|portail|reactivation|remboursement|secure|securite|suivi|support|update|validation|verif|verification|verify|service|services|taxe|taxes|prime|primes|premie|boete|amende|amendes|factuur|betaling|betalen|levering|pakket|retour|klant|bezorging|rekening|mon|my|mijn|sms|kyc|alerte|alert)$/;
/* Un nom court collé à un mot de guichet : « kbcvisa », « servicecsam », « ingbe ». */
var COLLES = 'be|belgie|belgique|belgium|info|infos|online|enligne|services?|clients?|login|secure|pay|payer|payment|web|portal|portail|bank|banque|banking|visa|card|carte|app|id|mobile|support|help|colis|parcel|pakket|paket|express|track|tracking|delivery|livraison|sms|verif|verify|verification|update|validation|shipping|suivi|facture|remboursement|factuur';
function soude(mots, d) {
  var apres = new RegExp('^' + d + '(' + COLLES + ')+$'), avant = new RegExp('^(my|mon|mijn|' + COLLES + ')+' + d + '(' + COLLES + ')*$');
  return mots.some(function (y) { return y.length > d.length ? (apres.test(y) ? true : (d === 'ing' ? false : avant.test(y))) : false; });
}
function imite(a, citees) {
  /* Cherche si une adresse emprunte le nom d'une marque connue. Rend { m, genre, p } ou null. */
  var b = base(a.hote), off = officielle(a.hote), trouve = facade(a, off);
  if (trouve ? true : off) return trouve;
  var tronc = a.montre.slice(0, a.montre.lastIndexOf('.')), mots = tronc.split(/[.-]/), colle = tronc.replace(/-/g, '').replace(INNOCENTS, '_'), nu = b.split('.')[0], doute = null;
  MARQUES.forEach(function (m) {
    if (trouve) return;
    m.mots.forEach(function (x) {
      if (trouve) return;
      var d = x.w, net = mots.indexOf(d) >= 0, p;
      if (!net) net = x.seul ? (x.courant ? false : soude(mots, d)) : colle.indexOf(d) >= 0;
      if (net) {
        p = nu === d ? 2 : 3;
        if (p === 3) if (mots.some(function (y) { return GUICHET.test(y); })) p = 4;
        if (PARTOUT.test(b)) if (b === a.montre.replace(/^www\./, '')) p = 1;
        if (x.courant) p = citees.indexOf(m) >= 0 ? 3 : (p === 4 ? 2 : 1);
        net = { m: m, genre: nu === d ? 'jumeau' : 'emprunt', p: p, vu: d };
        if (p > 1) trouve = net; else doute = doute || net;
        return;
      }
      if (x.seul) return;
      if (mots.some(function (y) { return y === d ? false : deguise(y) === deguise(d); })) { trouve = { m: m, genre: 'lettres', p: 4, vu: d }; return; }
      if (d.length < 6 ? true : VOISINS.test(d)) return;
      if (mots.some(function (y) { return y.length > 4 ? unEcart(y, d) : false; })) trouve = { m: m, genre: 'lettres', p: 3, vu: d };
    });
  });
  return trouve || doute;
}

/* ---- Les signes lus dans le texte. lien : ne compte que si le message mène à un site inconnu.
   p : 1 indice, 2 signe, 3 signe sérieux, 4 à lui seul alarmant.
   ph : cherché phrase par phrase ; tout : cherché dans l'ensemble ; nie : une phrase qui dit « ne ... jamais » ne compte pas. ---- */
var DEMANDE = '(communiqu|donne[rz]|envoy|transm|confirm|introdui|saisi|entre[rz]|encod|indiqu|fourni|met(tre|tez) a jour|actualis|verifi|complet|rempli|valide[rz]|geef|bevestig|vul |invoer|verstuur|stuur|confirm|enter|provide|update|verify|submit)';
var SECRET = '(code pin|pincode|pin code|\\bpin\\b|numero de (votre |ta |la )?carte|kaartnummer|card number|code de securite|\\bcv[vc]2?\\b|codes? (recus?|sms|de confirmation|de verification|du lecteur|digipass|a usage unique)|digipass|lecteur de carte|kaartlezer|phrase (secrete|de recuperation)|(12|24|douze|vingt-quatre) mots|mots de recuperation|seed phrase|recovery (phrase|words))';
var DONNEES = '(mots? de passe|wachtwoord|password|identifiants|(coordonnees|donnees|informations) (bancaires|de paiement|personnelles)|bankgegevens|bank details|(numero|copie|photo) de (votre |ta )?carte d.identite)';
var REGLES = [
  { id: 'secret', p: 4, nie: 1, ph: new RegExp(DEMANDE + '.{0,80}' + SECRET + '|' + SECRET + '.{0,60}' + DEMANDE), ti: 'Il demande un code secret', po: "Ni une banque, ni itsme, ni un service public ne demande un code PIN, un code reçu par SMS ou un code de lecteur de carte. Celui qui le demande veut s'en servir.", ve: "Ne donnez rien. Si c'est fait, appelez Fraudstop au 078 170 170." },
  { id: 'donnees', doux: 1, p: 3, nie: 1, ph: new RegExp(DEMANDE + '.{0,80}' + DONNEES), ti: 'Il demande vos identifiants ou vos données', po: "« Confirmer » ou « mettre à jour » ses données par un lien reçu est le geste que cherchent la plupart des faux messages.", ve: "Ouvrez l'app ou tapez l'adresse vous-même : une vraie demande vous y attendra." },
  { id: 'itsme', doux: 1, p: 3, nie: 1, ph: /(confirm|valide[rz]|approuv|reactiv|active[rz]|met(tre|tez) a jour|renouvel|bevestig|activeer).{0,60}\bitsme\b|\bitsme\b.{0,60}(expir|suspend|reactiv|bloqu|mise? a jour|met(tre|tez) a jour|renouvel|geblokkeerd|verlop)/, ti: 'Il veut une action dans itsme', po: "itsme n'envoie jamais de lien pour réactiver un compte. Valider une demande que vous n'avez pas lancée vous-même, c'est signer pour quelqu'un d'autre.", ve: "Refusez, puis ouvrez l'app itsme vous-même." },
  { id: 'menace', doux: 1, p: 2, nie: 0, ph: /(compte|acces|carte|colis|abonnement|profil|ligne|boite|adresse|dossier|account|rekening|kaart|pakket).{0,60}(suspend|bloqu|clotur|desactiv|restrei|supprim|ferme|sera (limite|retourne|detruit|renvoye)|geblokkeerd|opgeschort|afgesloten|afsluiting|locked|blocked|terminated|closed)|(paiements?|services?|versements?).{0,40}(bloqu|suspend|interromp)|(reservation|commande|livraison).{0,40}(annulee?|etre annul)|eviter l'interruption|sous peine de|\bhuissier|deurwaarder|poursuites|saisie (sur|de vos)|legal action|coupure (d'eau|de courant|du service)|frais supplementaires|majoration/, ti: 'Il menace', po: 'Un compte bloqué, un colis renvoyé, un huissier : la peur sert à vous faire agir avant de réfléchir.', ve: 'Une vraie mesure de ce genre ne disparaît pas en une heure. Prenez le temps de vérifier ailleurs.' },
  { id: 'presse', doux: 1, p: 2, nie: 0, ph: /(sous|dans (les|un delai de)|d'ici|endeans|avant|pendant|plus que) ?(les )?(\d+|vingt-quatre|quarante-huit|quelques) ?(h\b|heures|minutes|min\b)|(sous|dans les) (\d|deux|trois|cinq) jours,? (sinon|faute|sans quoi)|sous (\d|deux|trois|cinq) jours|immediatement|sans delai|sans attendre|au plus vite|\burgent|dernier (rappel|avertissement|avis|delai)|derniere (relance|chance)|avant (minuit|ce soir)|expire (aujourd.hui|bientot|ce soir|dans|sous)|binnen (de )?\d+ (uur|dagen)|onmiddellijk|vandaag nog|dringend|laatste (herinnering|waarschuwing)|within \d+ (hours|days)|immediately|final (notice|reminder|warning)/, ti: 'Il vous presse', po: "L'urgence est le ressort commun à presque toutes les arnaques : elle vous prive du temps de vérifier.", ve: "Laissez passer une heure. Rien d'honnête ne se perd en une heure." },
  { id: 'rembourse', doux: 1, p: 2, nie: 0, ph: /(remboursement|trop-percu|montant remboursable|terugbetaling|refund).{0,120}(cliqu|confirm|verifi|formulaire|\blien\b|scann|valide|recuper|reclam|klik|bevestig|click)|(cliqu|confirm|verifi|recuper|reclam|scann|valide|klik|click).{0,120}(remboursement|trop-percu|terugbetaling|refund)/, ti: "Il promet de l'argent qui vous revient", po: "Le faux remboursement est l'hameçon préféré des messages signés « SPF Finances » ou « mutualité ». Un vrai remboursement arrive sur votre compte sans que vous le réclamiez par un lien.", ve: "Regardez dans MyMinfin ou dans l'app de votre mutualité, sans utiliser le lien reçu." },
  { id: 'fraiscolis', doux: 1, p: 2, nie: 0, ph: /(frais|droits|taxes?|supplement|kosten).{0,60}(livraison|douan|dedouanement|reexpedition|affranchissement|\bport\b|colis|levering|invoer)|(livraison|douan|colis|pakket|bezorging).{0,80}(\d+[,.]\d\d ?(€|euros?|eur)|€ ?\d)/, ti: 'Il réclame de petits frais pour un colis', po: 'Le montant est petit exprès : il paraît anodin. Le but est le numéro de votre carte, pas les deux euros.', ve: "Entrez vous-même le numéro de suivi sur le site ou dans l'app du transporteur." },
  { id: 'gain', doux: 1, p: 2, nie: 0, ph: /vous avez (ete (selectionne|tire|choisi)|gagne)|(heureux|grand) gagnant|vous etes (le |la |notre )?gagnant|\bloterie\b|tirage au sort|u hebt gewonnen|you('ve| have) won|cadeau (gratuit|offert) .{0,40}(cliqu|sondage)|(sondage|enquete).{0,60}(cadeau|recompense|iphone)/, ti: 'Il annonce un gain', po: "On ne gagne pas à un tirage auquel on n'a pas joué.", ve: "Cherchez le concours sur le site officiel de l'organisateur." },
  { id: 'heritage', doux: 1, p: 3, nie: 0, tout: /(heritage|succession|beneficiaire|\blegs\b|fonds|donation|inheritance|late client|next of kin)[\s\S]{0,200}(millions?|mio)\b|(millions?|mio)\b[\s\S]{0,200}(heritage|succession|beneficiaire|\blegs\b|donation|inheritance)/, ti: "Il promet une fortune", po: "L'héritage d'un inconnu est l'une des plus vieilles arnaques par e-mail. Des « frais de dossier » suivront, puis d'autres.", ve: 'Une succession passe par un notaire : son nom se vérifie sur notaire.be.' },
  { id: 'cadeau', p: 3, nie: 0, ph: /(achet|achat|envoy|photo|gratt|procur|besoin de|buy|koop).{0,80}(cartes?[- ]cadeaux?|cadeaubon|gift ?cards?|paysafe ?card|transcash|neosurf|\bpcs\b|(cartes?|coupons?|recharges?) (itunes|apple|google play|steam|amazon))/, ti: 'Il veut être payé en cartes cadeaux', po: "Aucune administration, aucun patron, aucune entreprise ne se fait payer en cartes cadeaux. Ces codes ne se remboursent pas.", ve: "Appelez la personne censée écrire, au numéro que vous connaissez déjà." },
  { id: 'crypto', doux: 1, p: 3, nie: 0, ph: /(envoy|vers|transf|pay|depos|invest|send|stuur|betaal).{0,100}(bitcoins?|\bbtc\b|\busdt\b|ethereum|cryptomonnaies?|\bcrypto\b)|(bitcoins?|\bbtc\b|\busdt\b).{0,60}(adresse|portefeuille|wallet)/, ti: 'Il parle de payer en cryptomonnaie', po: 'Un paiement en cryptomonnaie ne se bloque pas et ne se récupère pas. Les escrocs le savent.', ve: "N'envoyez rien. La FSMA tient une liste de sites d'investissement frauduleux." },
  { id: 'compte', p: 3, nie: 0, ph: /(nouveaux?|nouvelles?|nieuwe?|new) (numero de compte|compte( bancaire)?\b|iban|\brib\b|coordonnees (bancaires|de paiement)|rekeningnummer|bank (account|details))|(changement|modification) (de|du|des|d') ?(notre |nos )?(numero de )?(compte|iban|\brib\b|banque|coordonnees bancaires)|(compte|iban|coordonnees bancaires) (a|ont|est|sont) (change|ete (modifie|change))|avons change de (banque|compte)/, ti: 'Il annonce un nouveau numéro de compte', po: "C'est la fraude à la facture : le montant est juste, le fournisseur est le vôtre, seul le compte a changé. L'escroc a parfois lu les vrais échanges.", ve: "Téléphonez au fournisseur, au numéro d'une ancienne facture, avant de payer." },
  { id: 'silence', p: 3, nie: 0, ph: /n'en parle[rz]? (a|avec) personne|ne (le |la |les |lui )?(dites|dis|parlez|parle)[^.]{0,40}(personne|banque|famille|collegue|police)|garde[rz]? (ceci|cela|cette|le|ce)[^.]{0,30}(secret|pour (vous|toi))|en toute discretion|cela doit rester entre nous|do not (tell|discuss)/, ti: 'Il vous demande de vous taire', po: "Quand quelqu'un vous interdit d'en parler, c'est qu'un proche verrait la supercherie.", ve: "Faites exactement l'inverse : montrez le message à quelqu'un." },
  { id: 'chantage', p: 4, nie: 0, tout: /(webcam|camera)[\s\S]{0,200}(enregistr|film|video|record)|(video|images?|enregistrement)s? (de vous|intimes?)|sites? (pour adultes|pornographiques?)|(pirate|infecte|hacked|infected)[\s\S]{0,40}(votre|ton|vos|your) (appareil|ordinateur|telephone|compte|systeme|device|computer)/, ti: 'Il fait du chantage', po: "Ces messages partent par milliers, sans vidéo ni piratage. Un ancien mot de passe cité dans le texte vient d'une fuite de données, pas de votre ordinateur.", ve: 'Ne payez pas, ne répondez pas. Si le mot de passe cité est encore utilisé, changez-le.' },
  { id: 'convocation', p: 4, nie: 0, tout: /(europol|interpol|brigade (de|des)|police (federale|judiciaire)|procureur|commissaire)[\s\S]{0,700}(pedopornograph|pornograph|exhibition|cyberpornograph|mandat d'arret|infractions? (sexuelle|grave)|reglement a l'amiable|sous peine d'arrestation)|(pedopornograph|cyberpornograph|mandat d'arret)[\s\S]{0,500}(europol|interpol|police|procureur|brigade)/, ti: 'Il joue la police', po: "La police et la justice n'accusent personne par e-mail et ne proposent pas d'arrangement contre de l'argent.", ve: 'Supprimez-le après signalement. En cas de doute, appelez votre zone de police.' },
  { id: 'programme', p: 4, nie: 0, ph: /\b(anydesk|teamviewer|rustdesk|quicksupport|supremo|ultraviewer)\b|(touche )?win(dows)? ?\+ ?r\b|(coll|copi|execut|tap|past)[a-z]* .{0,60}(powershell|terminal|invite de commandes?|cette commande|this command)/, ti: 'Il veut installer un programme ou lancer une commande', po: "Un logiciel de prise en main à distance ou une commande à coller donne votre appareil à un inconnu.", ve: "Refusez. Si c'est fait, coupez le wifi, puis appelez votre banque depuis un autre appareil." },
  { id: 'appli', doux: 1, p: 4, nie: 0, ph: /(install|telecharg)[a-z]* .{0,50}(logiciel|application|programme|\bapk\b|certificat).{0,60}(securite|assistance|distance|verifi|protection|mise a jour)/, ti: 'Il veut vous faire installer un programme', po: "Un programme installé à la demande d'un inconnu lui donne votre appareil.", ve: "Installez vos applications depuis l'App Store ou Google Play seulement, en les cherchant vous-même." },
  { id: 'support', p: 4, nie: 0, tout: /(virus|infecte|pirate|infected|hacked)[\s\S]{0,200}(appelez|contactez|telephonez|call)[\s\S]{0,80}(support|technicien|assistance|microsoft|apple|\d{2}[ .\/]?\d{2})/, ti: 'Il joue le dépanneur', po: "Aucun fabricant ne surveille votre ordinateur à distance, et aucun ne vous demande de l'appeler. Au bout du fil, on vous fera installer un programme.", ve: "Fermez la fenêtre ou supprimez le message. N'appelez pas ce numéro." },
  { id: 'renvoicarte', p: 4, nie: 1, tout: /carte[\s\S]{0,160}(coursier|(a|chez|passer[a-z]*|votre) (votre )?domicile|(dans|sous) une enveloppe|coupee? en deux|renvoye[rz] l'ancienne)|(coursier|collaborateur)[\s\S]{0,100}(recuper|cherch|repren|emport)[\s\S]{0,40}carte|carte[\s\S]{0,120}(coursier|collaborateur|collegue|agent|quelqu'un|employe)[^.]{0,60}(la (prendre|chercher|recuperer|reprendre)|(prendre|chercher|recuperer|reprendre) la carte)|(renvoye[rz]|remette[rz]|coupe[rz]) (votre|l'|la)[^.]{0,30}carte/, ti: 'Il veut récupérer votre carte', po: "Aucune banque n'envoie quelqu'un chercher une carte, et aucune ne la fait renvoyer, même coupée : la puce suffit à l'escroc.", ve: "N'ouvrez à personne. Appelez votre banque au numéro inscrit au dos de la carte." },
  { id: 'comptesur', p: 4, nie: 1, ph: /(transfer|vers|vire|virer|deplac|mett|place).{0,90}compte (securise|de securite|provisoire|temporaire|protege|coffre)|compte (securise|de securite|provisoire|protege).{0,60}(ouvert|votre nom|transfer)|veilige rekening|safe account/, ti: "Il propose un compte « sécurisé »", po: "Le compte sécurisé n'existe pas. L'argent que vous y versez part chez l'escroc, et c'est vous qui avez signé le virement.", ve: 'Appelez votre banque vous-même, au numéro inscrit au dos de votre carte.' },
  { id: 'codesms', p: 4, nie: 1, ph: /code.{0,20}(\d|quatre|cinq|six|huit)[- ]chiffres.{0,90}(transf|renvo|envo(ie|yer)|donne|communiqu)|code.{0,30}(que tu as|que vous avez) recu.{0,60}|(transf|renvo|envoi[es]?|envoyer|donne|dis)[a-z-]*.{0,40}(le|ce) code/, ti: 'Il vous demande un code reçu par SMS', po: "Ce code est la clé de votre propre compte WhatsApp, itsme ou bancaire. Le transmettre, c'est donner le compte.", ve: 'Ne le donnez à personne, pas même à un ami. Appelez-le : son compte est sans doute déjà volé.' },
  { id: 'rappeler', doux: 1, p: 3, nie: 0, tout: /(achat|commande|paiement|connexion)[\s\S]{0,120}(pas vous|pas a l'origine|pas effectue|pas reconnu)[\s\S]{0,80}(appele[rz]|contacte[rz]|compose[rz])(?![^\n]{0,60}078.?170.?170)[^\n]{0,60}\d\d|(operation|transaction|paiement|achat|debit|retrait|virement|connexion|commande)s?[^.]{0,80}(suspect|inhabituel|frauduleu|non autoris|en attente|detecte|bloque)[\s\S]{0,200}(appele[rz]|rappele[rz]|contacte[rz]|compose[rz]|joigne[rz])(?![^\n]{0,60}078.?170.?170)[^\n]{0,60}\d\d/, ti: "Il vous fait appeler un numéro", po: "Au bout du fil, un faux employé de banque vous fera signer vous-même les virements.", ve: "N'appelez pas ce numéro. Prenez celui qui est au dos de votre carte, ou Fraudstop : 078 170 170." },
  { id: 'acheteur', doux: 1, p: 3, nie: 0, ph: /(recevoir|recuperer|encaisser|toucher) (votre |vos |l'|le |les )(argent|paiement|fonds|virement|somme|montant).{0,120}(confirm|cliqu|ici|\blien\b|carte|formulaire|http)|(confirm|cliqu|carte|formulaire).{0,120}(recevoir|recuperer|encaisser) (votre |vos |l'|le |les )(argent|paiement|fonds|virement)|(0,\d\d?|\b1(,00)?) ?(€|euros?).{0,60}verifi/, ti: 'Il faut payer ou se connecter pour être payé', po: "Pour recevoir de l'argent, un numéro de compte suffit. On ne vous demande ni carte, ni code, ni connexion.", ve: "Restez dans la messagerie du site de vente, et n'acceptez que les espèces ou un virement déjà arrivé." },
  { id: 'detresse', p: 3, nie: 0, tout: /(je suis|j'ai|je me suis|on m'a)[^.]{0,60}(coince|bloque|vole|perdu|accident|hopital)[\s\S]{0,160}(etranger|portefeuille|passeport|vacances|douane)[\s\S]{0,260}(virement|argent|preter|prete|avance[rz]?|\d+ ?(€|euros?))/, ti: "Un proche en détresse demande de l'argent", po: "Le compte d'un ami piraté sert à écrire à tout son carnet d'adresses. La panique fait le reste.", ve: 'Appelez cette personne, ou un proche commun, avant tout.' },
  { id: 'virement', doux: 1, p: 3, nie: 0, ph: /virement.{0,70}(urgent|confidentiel|discret|immediat)|(urgent|confidentiel).{0,70}virement/, ti: 'Il commande un virement urgent', po: "Le faux patron pressé est un classique : ton pressant, affaire confidentielle, et surtout pas de coup de fil.", ve: 'Allez voir la personne, ou appelez-la au numéro que vous connaissez.' },
  { id: 'injoignable', p: 2, nie: 0, ph: /n'appelle[sz]? pas|ne (m'|me |nous )?(appele|telephone|rappele)[a-z]* pas|(reponds|repondez|ecri[st]|ecrivez|contacte[rz]?)[a-z-]*.{0,20}(seulement|uniquement|exclusivement) (par|via|sur) |plus de reseau|je suis injoignable|ne peux pas (parler|telephoner|decrocher)/, ti: "Il ne veut pas qu'on l'appelle", po: "Une voix trahirait la supercherie. C'est justement pour cela qu'il faut appeler.", ve: 'Appelez, au numéro que vous aviez déjà.' },
  { id: 'gains', doux: 1, p: 3, nie: 0, tout: /(gagne|gains?|benefices?|profits?|rendements?)[\s\S]{0,140}(trading|crypto|plateforme|robot|investi)|(trading|crypto|robot)[\s\S]{0,140}(gagne|gains?|benefices?|profits?)|(investi|commence)[a-z]* (avec|des|a partir de) (seulement )?\d+ ?(€|euros?)/, ti: 'Il vend un placement miracle', po: "Les premiers gains affichés sont inventés. Le jour où vous voulez retirer votre argent, il faut d'abord payer des « frais ».", ve: 'Cherchez le nom de la plateforme dans les mises en garde de la FSMA, sur fsma.be.' },
  { id: 'reserve', p: 3, nie: 0, lien: 1, tout: /reservation[\s\S]{0,220}(carte|paiement)[\s\S]{0,80}(confirm|verifi|valid|echou)|(verifi|confirm|valid)[^.]{0,40}carte[\s\S]{0,160}reservation/, ti: 'Il vous fait reconfirmer une réservation', po: "Des comptes d'hôtels sont piratés pour écrire à de vrais clients. Le séjour est réel, la demande de paiement ne l'est pas.", ve: "Ouvrez l'app du site de réservation, ou appelez l'hôtel." },
  { id: 'debit', p: 2, nie: 0, lien: 1, tout: /(retrait|prelevement|debite|preleve|renouvele|renouvellement|abonnement|commande)[\s\S]{0,180}(annul|interromp|rembours|stopper|contest|resili)/, ti: 'Il annonce un prélèvement à annuler', po: "L'abonnement n'existe pas. C'est la page d'« annulation » qui vole le numéro de carte.", ve: "Regardez votre compte dans l'app de votre banque : s'il n'y a rien, il n'y a rien." },
  { id: 'impaye', p: 2, nie: 0, lien: 1, ph: /impaye|n'(a|ont) pas (encore )?ete (paye|regle|acquitte)|mise en demeure|\barrieres? (de|d')|recouvrement|\bamende|regularis|solde (du|restant)|onbetaald|nog niet betaald|achterstallig|unpaid|overdue/, ti: 'Il réclame une dette', po: "De vrais rappels arrivent par e-mail, les faux aussi. Une vraie dette se retrouve dans votre espace client, ou sur une facture que vous avez déjà.", ve: "Ouvrez votre espace client vous-même, sans passer par ce lien." },
  { id: 'prime', p: 2, nie: 0, lien: 1, ph: /\b(primes?(?! video)|allocations?|indemnites?|cheques?|bons? d'achat|premie|toelage)\b.{0,100}(droit|€|introdui|demand|reclam|recuper|recevoir|recht)|droit a (un|une) (prime|aide|allocation|cheque)/, ti: 'Il promet une prime', po: "Une prime se demande sur le site d'une administration, dont l'adresse finit en .be et que vous pouvez taper vous-même.", ve: "Cherchez la prime sur le site de votre Région ou de votre commune." },
  { id: 'dossier', p: 2, nie: 0, lien: 1, ph: /(dossier|donnees|adresse|informations|profil|compte|gegevens|adres).{0,80}(incomplet|incorrect|manqu|mise?s? a jour|a completer|a actualiser|bijwerken|bijgewerkt|onvolledig)|(complete[rz]|actualise[rz]|mett(re|ez) a jour).{0,60}(dossier|donnees|adresse|informations|profil|compte)|(incomplete|incorrect|wrong|update your) (delivery )?(address|details|information)/, ti: 'Il vous fait compléter vos données', po: "« Dossier incomplet », « adresse à corriger » : le formulaire sert à tout vous prendre, une case à la fois.", ve: "Si un vrai dossier existe, il est dans l'app ou l'espace client que vous utilisez d'habitude." },
  { id: 'carte', p: 2, nie: 0, lien: 1, ph: /(carte|kaart|card).{0,60}(expir|vervalt|verloopt|a renouveler|remplac|perime)|(nouvelle|nieuwe|new) (carte|kaart|card|bankkaart)/, ti: 'Il annonce une carte à remplacer', po: "Votre banque ou votre mutualité envoie la nouvelle carte d'elle-même, sans rien demander.", ve: "Vérifiez la date sur votre carte, puis dans l'app officielle." },
  { id: 'boite', p: 2, nie: 0, lien: 1, ph: /(stockage|boite( mail| e-mail)?|quota|messagerie|storage|mailbox|opslag).{0,60}(plein|satur|depass|presque|atteint|full|vol\b|expir)|quarantaine|messages? (entrants? )?(en attente|bloques?|non (lus?|remis))|undelivered/, ti: 'Il invente un problème de boîte ou de stockage', po: "« Boîte pleine », « messages en quarantaine » : le bouton mène à une fausse page de connexion.", ve: "Regardez l'espace restant dans les réglages de votre téléphone ou de votre messagerie." },
  { id: 'partage', p: 2, nie: 0, lien: 1, ph: /(partage|envoye|transmis|depose) (un|le|des|ce) (document|fichier|dossier)|(nouveau|nouvel|nouveaux|nieuwe?|new) (document|message vocal|fichier|voicemail|spraakbericht|fax)|document.{0,40}(a signer|en attente|signature)|message vocal|gedeeld|shared a (file|document)/, ti: "Il fait miroiter un document à ouvrir", po: "Le faux document partagé demande de se « connecter » pour l'ouvrir. C'est le mot de passe qu'il veut.", ve: "Demandez à la personne, de vive voix ou par un autre canal, si elle l'a envoyé." },
  { id: 'qr', doux: 1, p: 2, nie: 0, ph: /(scann|flash|scan)[a-z]* .{0,60}(qr|code)|qr[- ]?code.{0,60}(scann|flash|confirm|valid|pay)/, ti: 'Il fait scanner un QR code', po: "Un QR code dans un e-mail cache un lien que vous ne pouvez pas lire, et vous fait passer sur votre téléphone, où l'adresse s'affiche à peine.", ve: "Ne le scannez pas. Tapez vous-même l'adresse du site officiel." },
  { id: 'lecteur', p: 4, nie: 1, tout: /(conseiller|collaborateur|agent|service|collegue)[\s\S]{0,60}(contacter|appeler|telephoner|rappeler)[\s\S]{0,140}(lecteur de carte|digipass|carte a portee|votre carte)/, ti: 'Il annonce un appel de « votre banque »', po: "Le faux conseiller connaît votre nom, votre banque, parfois votre solde. Il vous fera signer les virements avec votre propre lecteur de carte.", ve: 'Raccrochez et rappelez vous-même le numéro inscrit au dos de votre carte.' },
  { id: 'proche4', p: 4, nie: 0, tout: /\b(maman|papa|mamy|papy|mama|mum|dad|coucou)\b[\s\S]{0,160}(nouveau numero|(mon|ma) (gsm|telephone|portable)[\s\S]{0,40}(casse|tombe|perdu|vole)|nieuw(e)? nummer|new number)[\s\S]{0,300}(factur|payer|virement|vire[rz]?|avance[rz]?|argent|\d ?(€|euros?)|betalen|overmaken|pay\b|money)/, ti: "Un « proche » change de numéro et parle d'argent", po: "C'est le scénario exact de la fraude au faux enfant : téléphone cassé, nouveau numéro, facture urgente.", ve: "Appelez votre proche sur son ancien numéro. S'il décroche, l'affaire est réglée." },
  { id: 'surtoi', p: 3, nie: 0, ph: /c'est (bien )?(toi|vous) (sur|dans) (cette|la|ce|ces) (video|photo|image|article)|(trouve|vu) (ca |quelque chose )?sur toi|is this you|signale (ton|votre) compte (par erreur|sans le vouloir)|vote[rz]? pour (moi|ma|mon|elle|lui)/, ti: 'Un ami joue sur votre curiosité', po: "« C'est toi sur cette vidéo ? » : le compte de votre ami a été volé, et le lien sert à voler le vôtre.", ve: "Demandez-lui de vive voix, ou par une autre app." },
  { id: 'proche', p: 3, nie: 0, tout: /\b(maman|papa|mamy|papy|mama|mum|dad|coucou)\b[\s\S]{0,160}(nouveau numero|(mon|ma) (gsm|telephone|portable)[\s\S]{0,40}(casse|tombe|perdu|vole)|nieuw(e)? nummer|new number)/, ti: 'Il se dit de la famille, avec un nouveau numéro', po: "L'enfant au téléphone cassé qui a besoin d'argent est une arnaque très répandue, par SMS et WhatsApp.", ve: "Appelez votre proche sur son ancien numéro. S'il décroche, c'est réglé." },
  { id: 'facile', doux: 1, p: 3, nie: 0, tout: /\d+ ?(€|euros?|eur)[\s\S]{0,30}(par jour|par heure|\/ ?jour)[\s\S]{0,200}(whatsapp|telegram|domicile|teletravail)|rendement (garanti|de \d+ ?%)|(doublez|multipliez) (votre|vos)|\d ?(€|euros?) investis|(sans risque|garanti)[\s\S]{0,60}(investiss|trading)|(investiss|trading)[\s\S]{0,80}(sans risque|garanti)/, ti: "Il promet de l'argent facile", po: "Un gain garanti n'existe pas. Les premiers euros reviennent parfois, pour vous faire verser davantage.", ve: 'Cherchez le nom de la société dans les mises en garde de la FSMA, sur fsma.be.' },
  { id: 'piece', p: 3, nie: 0, ph: /(^|[\s"'(:])[^\s\/@]{2,80}\.(html?|shtml|zip|rar|7z|iso|img|exe|msi|scr|js|vbs|bat|cmd|jar|apk|svg|docm|xlsm|lnk|one)(?=$|[\s"'),;.(])/, ti: 'Il joint un fichier à risque', po: 'Ce type de fichier peut ouvrir une fausse page ou lancer un programme. Une vraie facture arrive en PDF.', ve: "Ne l'ouvrez pas. Demandez le document à l'expéditeur par un autre canal." },
  { id: 'salut', doux: 1, p: 1, nie: 0, ph: /^\W*(bonjour,? |bonsoir,? )?(chere?s?|beste|geachte|dear)( ?\(e\)| ?\/ ?chere| ?ou cher)?,? (client|utilisat|abonne|contribuable|citoyen|membre|affilie|assure|titulaire|klant|gebruiker|customer|user|member)/, ti: 'Il ne connaît pas votre nom', po: "« Cher client » reste fréquent dans les envois en masse. L'inverse ne prouve rien : avec les fuites de données, un escroc peut très bien connaître votre nom.", ve: '' }
];
var NEGATION = /\b(jamais|n'|ne |never|do not|don't|nooit|geen|niet)\b|\bn'/;

function extraire(texte, i, n, deb, fin) {
  /* Le bout de message qui a déclenché le signe, coupé proprement, sans sortir de sa phrase. */
  var d = Math.max(deb, i - 60), f = Math.min(fin, i + Math.min(n, 150) + 60);
  while (d > deb ? /\S/.test(texte[d - 1]) : false) d--;
  while (f < fin ? /\S/.test(texte[f]) : false) f++;
  if (f - d > 240) f = d + 240;
  return (d > deb ? '… ' : '') + texte.slice(d, f).replace(/\s+/g, ' ').trim() + (f < fin ? ' …' : '');
}

function ibanValide(s) {
  var t = (s.slice(4) + s.slice(0, 4)).replace(/[A-Z]/g, function (c) { return c.charCodeAt(0) - 55; }), r = 0, i;
  for (i = 0; i < t.length; i++) r = (r * 10 + Number(t[i])) % 97;
  return r === 1;
}

function motsEntiers(texte, d, f) {
  /* Étend un repère aux mots entiers, et le garde court : c'est un coup de surligneur. */
  if (f - d > 95) f = d + 95;
  while (d < f ? /[\s"'(:,;.!?«]/.test(texte[d]) : false) d++;
  while (d > 0 ? /[^\s"'(«:,;.!?<]/.test(texte[d - 1]) : false) d--;
  while (f < texte.length ? /[^\s"')»:,;.!?>]/.test(texte[f]) : false) f++;
  while (f > d ? /[\s,;:]/.test(texte[f - 1]) : false) f--;
  return [d, f];
}

function analyser(brut, liens, coches) {
  liens = liens || []; coches = coches || {};
  var texte = String(brut || '').slice(0, 60000).normalize('NFC').replace(/\r\n?/g, '\n');
  var signes = [], constats = [], domaines = [], vus = {}, reperes = [];
  function signe(id, p, ti, po, ve, ex) {
    var deja = signes.filter(function (s) { return s.id === id; })[0];
    if (deja) { if (deja.p >= p) return; signes.splice(signes.indexOf(deja), 1); }
    signes.push({ id: id, p: p, ti: ti, po: po, ve: ve || '', ex: ex || '' });
  }

  function repere(id, d, f, vers) { var z = vers ? [d, f] : motsEntiers(texte, d, f); reperes.push({ id: id, d: z[0], f: z[1], vers: vers || '' }); }

  /* 1. L'en-tête complet, si quelqu'un l'a collé : on n'en garde que les lignes utiles. */
  var entete = '', dmarc = '', m;
  if (/^(received|authentication-results|return-path|dkim-signature|mime-version):/im.test(texte)) {
    var coupe = texte.search(/\n[ \t]*\n/);
    entete = (coupe < 0 ? texte : texte.slice(0, coupe)).replace(/\n[ \t]+/g, ' ');
    var corps = coupe < 0 ? '' : texte.slice(coupe);
    if (/content-transfer-encoding: *(base64|quoted-printable)|^--[\w=.-]{8,}/im.test(corps + entete)) { corps = ''; constats.push("Vous avez collé le code source de l'e-mail : nous avons lu son en-tête. Collez aussi le texte du message, tel que vous le voyez, pour qu'il soit examiné."); }
    var lignes = entete.split('\n').filter(function (l) { return /^(from|reply-to|subject|return-path):/i.test(l); });
    m = entete.match(/dmarc=(\w+)/i);
    if (m) {
      if (/^fail$/i.test(m[1])) dmarc = m[0];
      if (/^pass$/i.test(m[1])) constats.push("La signature du domaine (DMARC) est bonne : le message vient bien du domaine affiché. Cela ne dit pas si ce domaine est honnête, ni si la boîte a été piratée.");
    }
    texte = lignes.join('\n') + '\n' + corps;
  }
  texte = texte.replace(/([^\n.!?:;>])\n(?=[a-zà-ÿ(])/g, '$1 ');
  var plat = sans(texte);

  /* 2. Les adresses. Une marque citée n'est pas forcément l'auteur : « livré par bpost » n'est pas « bpost : votre colis ». */
  var citees = MARQUES.filter(function (x) { return x.t ? x.t.test(plat) : (x.T ? x.T.test(texte) : false); });
  function reclame(x) {
    var r = new RegExp((x.t || x.T).source, 'g'), lieu = x.t ? plat : texte, y, i, av, ap, n = 0;
    while ((y = r.exec(lieu)) !== null) {
      if (n++ > 30) break;
      i = y.index + y[0].search(/[a-z0-9]/i);
      av = plat.slice(plat.lastIndexOf('\n', i - 1) + 1, i).slice(-160); ap = plat.slice(y.index + y[0].length, y.index + y[0].length + 60);
      if (/^\W*(de|from|van|von|exp[a-z]*|afzender)\s*:/.test(av)) return true;
      av = av.replace(/^\W*(objet|subject|onderwerp|betreft?|sujet)\s*:/, '');
      if (/^\W*(l'equipe|equipe|le service|service|votre|la|le|les|your|uw|team|support)?\W*$/.test(av)) if (/^\W*($|\n|[:|>-]|vous|a |ne |n'|informe|detecte|bloque|suspend|heeft|has|u )/.test(ap) ? true : /^\W*(l'equipe|equipe|le service|service|votre|your|uw|team|support)\W*$/.test(av)) return true;
      if (/\b(votre|vos|notre|nos|uw|your|onze|our)( [a-z'-]+){0,2} $/.test(av)) return true;
      if (/\b(equipe|service|service client|clientele|support|part|nom|client|conseiller|assistance)( de| du| des| d'| la| le| l')* ?$/.test(av)) return true;
    }
    return false;
  }
  var parle = citees.filter(function (x) { return x.discret ? false : true; }), reclamees = parle.filter(reclame);
  var brutes = [], occupe = texte, exp = null, repondre = null;
  occupe = occupe.replace(/^(?:\W{0,3})(à|a|to|aan|cc|cci|bcc|an)\s*:.*$/gim, ' ');
  occupe = occupe.replace(/^(\W{0,3}(?:répondre à|repondre a|reply-to|antwoord aan)\s*:.*)$/gim, function (l) { m = l.match(/@([^\s>"',;)]+)/); if (m) repondre = lireAdresse(m[1]); return ' '; });
  occupe = occupe.replace(/(?:mailto:)?([^\s<>"'(),;:@\[\]]{1,64})@((?:[^\s<>"'(),;:@\/\\\[\].]{1,63}\.){1,8}[^\s<>"'(),;:@\/\\\[\].]{2,})(?![\w\/@-])/g, function (tout, local, hote, pos) {
    /* « https://bpost.be@autre.com » n'est pas une adresse e-mail. */
    if (local.charAt(0) === '/') return tout;
    if (/https?:\/+\S*$/i.test(occupe.slice(Math.max(0, pos - 200), pos))) return tout;
    var a = lireAdresse(hote);
    if (!a) return tout;
    a.local = local; a.role = 'adresse'; a.pos = pos;
    brutes.push(a);
    return ' ';
  });
  if (brutes.length) {
    exp = brutes.filter(function (a) { return /(^|\n)\W{0,3}(de|from|van|von|exp[ée]diteur|afzender|return-path)\s*:[^\n]*$/i.test(texte.slice(0, texte.indexOf(a.local + '@' + a.montre))); })[0];
    if (!exp) if (/^\W*\S+@\S+\W*$/.test(texte.trim())) exp = brutes[0];
    if (!exp) if (/<\s*[^<>\s]+@/.test(texte.slice(0, 300))) exp = brutes[0];
    if (exp) exp.role = 'expediteur';
  }
  /* Une adresse affichée qui cache un lien n'est pas un lien : elle sera comparée à sa vraie destination. */
  liens.forEach(function (l) { var dit = (l.texte || '').trim(); if (/^\S+\.\S+$/.test(dit)) occupe = occupe.split(dit).join(' '); });
  occupe = occupe.replace(/https?:\/+[^\s<>"'»]+/gi, function (u) { var a = lireAdresse(u); if (a) { a.role = 'lien'; brutes.push(a); } return ' '; });
  occupe.replace(new RegExp('(^|[\\s<("\'«:])((?:[a-z0-9\\u00a1-\\uffff-]{1,63}\\.){1,8}(?:' + EXTENSIONS_NUES + '))((?:[\\/?#][^\\s<>"\'»]*)?)(?=$|[\\s>)"\'»,;:.!?])', 'g'), function (tout, av, hote, reste) { var a = lireAdresse(hote + reste); if (a) { a.role = 'lien'; brutes.push(a); } return tout; });
  if (dmarc) {
    var authentique = exp ? officielle(exp.hote) : null;
    signe('dmarc', authentique ? 4 : 3, "L'expéditeur n'est pas authentifié", "Votre messagerie a contrôlé la signature du domaine affiché (DMARC), et le contrôle a échoué. L'adresse que vous voyez est peut-être usurpée.", "N'en tenez pas compte, même si l'adresse semble parfaite.", dmarc);
  }
  liens.forEach(function (l) {
    if (!/^https?:/i.test(l.href)) return;
    var a = lireAdresse(l.href);
    if (!a) return;
    a.role = 'lien'; a.cache = 1; a.affiche = (l.texte || '').replace(/\s+/g, ' ').trim().slice(0, 120);
    brutes.push(a);
  });

  var imitees = [];
  brutes.forEach(function (a) {
    var origine = a, pire = null;
    function sg(id, p, ti, po, ve, ex) { signe(id, p, ti, po, ve, ex); if (pire ? p > pire.p : p > 1) pire = { id: id, p: p }; }
    var relaisDe = '', suite = null, k;
    if (a.role === 'lien') {
      for (k = 0; k < 3; k++) {
        suite = detour(a);
        if (!suite) break;
        relaisDe = /outlook/.test(a.hote) ? '' : base(a.hote);
        suite.role = a.role; suite.cache = a.cache; suite.affiche = a.affiche;
        a = suite;
      }
    }
    var b = base(a.hote), cle = a.role + '|' + a.hote, off = officielle(a.hote, a.reste), copie = imite(a, citees), avis = '', niveau = 0, outil = 0;
    var lien = a.role === 'lien', nomB = '« ' + b + ' »';
    var montreB = a.montre === a.hote ? b : a.montre;

    if (relaisDe) sg('detour', 1, 'Un lien fait un détour', 'Il passe par ' + relaisDe + ' avant de vous envoyer vers ' + nomB + '. Le nom rassurant du début ne dit rien de la destination.', '', '');
    if (a.leurre) if (lien) { niveau = 4; avis = "Le début de l'adresse est un leurre"; sg('leurre', 4, "Un lien porte un faux nom avant un « @ »", 'Dans un lien, tout ce qui précède « @ » est ignoré. Celui-ci affiche « ' + a.leurre.slice(0, 60) + ' » mais mène à ' + nomB + '.', '', a.brut); }
    if (/^\d+(\.\d+){3}$/.test(a.hote)) { niveau = 4; avis = "Une suite de chiffres, pas un nom"; sg('ip', 4, 'Un lien mène à une suite de chiffres', "Un site sérieux a un nom. Une adresse faite de chiffres cache qui se trouve derrière.", '', a.brut); }

    if (copie) {
      off = null; if (copie.p > 1) imitees.push(copie.m);
      niveau = Math.max(niveau, copie.p);
      var qui = copie.m.n, vrai = copie.m.o[0];
      if (copie.genre === 'facade') { avis = 'Imite ' + qui; sg('imite', 4, 'Une adresse se déguise en ' + copie.vu, "Le nom « " + copie.vu + " » y figure, mais au mauvais endroit. Le vrai propriétaire se lit juste avant le premier « / », en partant de la droite : ici, " + nomB + '.', copie.m.v || "Le vrai site est " + vrai + ". Tapez-le vous-même.", a.brut); }
      else if (copie.genre === 'lettres') { avis = 'Imite ' + qui; sg('imite', copie.p, 'Une adresse ressemble à celle ' + de(qui) + ', à une lettre près', 'Regardez « ' + montreB + ' » lettre par lettre : le vrai site est ' + vrai + '.', copie.m.v || 'Tapez vous-même ' + vrai + '.', a.brut); }
      else if (copie.p > 1) { avis = 'Porte le nom ' + de(qui) + ', mais absent de notre liste'; sg('imite', copie.p, 'Une adresse utilise le nom ' + de(qui), "N'importe qui peut réserver un nom qui contient « " + copie.vu + " ». Celui-ci, " + nomB + ", n'est pas dans notre liste des adresses officielles, où figure " + vrai + ". Notre liste n'est pas complète : c'est un signe, pas une preuve.", copie.m.v || 'Tapez vous-même ' + vrai + '.', a.brut); }
      else copie = null;
    } else if (off ? off.outil : false) {
      avis = 'Outil que tout le monde peut utiliser'; outil = 1; off = null;
    } else if (off) {
      avis = off.anonyme ? 'Site belge connu' : (off.long ? 'Site connu : ' + off.n : 'Vrai domaine ' + de(off.n));
    }
    if (a.role !== 'lien') {
      if (MESSAGERIES.test(a.hote)) {
        avis = 'Boîte que tout le monde peut ouvrir';
        off = null;
        if (a.role === 'expediteur') if (reclamees.length) {
          var c0 = reclamees[0], client = chez(a.hote, c0.o), gp = client ? (/^(no-?reply|do-?not-?reply|newsletter|notifications?)/i.test(a.local) ? 0 : 2) : 3;
          if (gp) { niveau = gp; sg('gratuite', gp, 'Il parle au nom ' + de(c0.n) + ' depuis une boîte ordinaire', "L'adresse finit par « @" + a.hote + " » : n'importe quel particulier peut en avoir une. " + (client ? 'Les clients ' + de(c0.n) + " ont eux aussi ce type d'adresse." : "Ce n'est pas une adresse " + de(c0.n) + '.'), c0.v || 'Contactez ' + c0.n + ' par son site ou son app.', a.local + '@' + a.montre); }
        }
      }
    } else if (!copie) {
      if (chez(a.hote, RACCOURCIS)) { niveau = Math.max(niveau, 2); avis = 'Lien raccourci : destination cachée'; sg('court', 2, 'Un lien raccourci cache sa destination', "Avec « " + b + " », impossible de savoir où l'on va avant d'y être. Nous ne l'ouvrons pas à votre place : ce serait prévenir l'expéditeur que vous avez cliqué.", "Une entreprise qui vous connaît n'a pas besoin de cacher son adresse.", a.brut); }
      else if (chez(a.hote, FORMULAIRES)) { niveau = Math.max(niveau, 2); avis = 'Formulaire que tout le monde peut créer'; niveau = Math.min(niveau, reclamees.length ? 2 : 1); outil = 1; sg('formulaire', reclamees.length ? 2 : 1, 'Un lien mène à un formulaire en ligne', "Google, Microsoft et d'autres laissent n'importe qui créer un formulaire à leur adresse. Le nom rassurant est celui de l'outil, pas celui de l'auteur.", "N'y écrivez ni mot de passe, ni numéro de carte.", a.brut); }
      else if (chez(a.hote, HEBERGEURS) ? true : /\.(blogspot|cloudns)\.[a-z.]{2,6}$/.test(a.hote)) { niveau = Math.max(niveau, 2); avis = 'Page que tout le monde peut créer'; sg('heberge', 2, 'Un lien mène à une page montée en quelques minutes', "« " + b + " » se trouve chez un hébergeur ouvert à tous. Une banque ou une administration n'y installe pas son espace client.", '', a.brut); }
      else if (chez(a.hote, RELAIS)) { avis = avis || "Outil d'envoi de lettres d'information : la destination finale est cachée"; }
    }
    if (!off) if (!copie) {
      if (/xn--/.test(a.hote)) { niveau = Math.max(niveau, 2); avis = avis || 'Contient des lettres spéciales'; sg('lettres', 2, 'Une adresse contient des lettres spéciales', "Des lettres d'autres alphabets ressemblent aux nôtres. Elles servent parfois à copier une adresse connue.", '', a.montre); }
      if (lien) if (b.split('.')[0].indexOf('-') > 0) if (b.split('.')[0].split('-').every(function (x) { return PASSEPARTOUT.test(x); })) { niveau = Math.max(niveau, 2); avis = avis || 'Des mots passe-partout'; sg('assemblage', 2, 'Le nom du site ne désigne personne', nomB + ' : des mots rassurants collés ensemble, sans le nom de personne. Une vraie entreprise met le sien.', '', a.montre); }
      if (EXTENSIONS_RARES.test(a.hote)) { niveau = Math.max(niveau, 1); avis = avis || 'Extension inhabituelle'; sg('extension', 1, "Une adresse finit par « ." + a.hote.split('.').pop() + ' »', "Cette extension n'a rien d'illégal, mais une banque ou un service public belge ne l'utilise pas.", '', a.montre); }
    }
    if (lien) if (a.schema === 'http') if (!off) sg('http', 1, 'Un lien sans « https »', "La page ne serait même pas chiffrée. L'inverse ne prouve rien : les faux sites ont eux aussi leur cadenas.", '', a.brut);

    /* Le texte affiché promet une adresse, le lien en ouvre une autre. */
    if (a.affiche) {
      var dit = /^\S+$/.test(a.affiche) ? (/@/.test(a.affiche) ? null : lireAdresse(a.affiche)) : null;
      if (dit) if (/^[a-z0-9-]+(\.[a-z0-9-]+)*\.[a-z]{2,}$/.test(dit.hote)) if (base(dit.hote) !== b) {
        var promis = officielle(dit.hote), pp = promis ? (promis === off ? 0 : 4) : (chez(a.hote, RELAIS) ? 0 : 2);
        if (chez(a.hote, RELAIS)) if (pp > 1) pp = 1;
        if (pp) { niveau = Math.max(niveau, pp); avis = 'Le message affichait « ' + dit.montre + ' »'; sg('masque', pp, 'Un lien ment sur sa destination', "Le message affiche « " + dit.montre + " », mais le lien ouvre " + nomB + ". " + (pp < 4 ? "Les lettres d'information le font parfois pour compter les clics." : "Il n'y a aucune bonne raison à cela."), '', a.affiche + ' → ' + a.brut); }
      }
    }
    if (!avis) if (!off) avis = 'Nom inconnu';
    if (pire) {
      var mot = a.cache ? a.affiche : (a.role === 'lien' ? origine.brut : a.local + '@' + a.montre), ou = mot ? texte.toLowerCase().indexOf(mot.toLowerCase()) : -1;
      if (ou >= 0) repere(pire.id, ou, ou + mot.length, a.cache ? b : ' ');
    }
    if (vus[cle]) { if (niveau > vus[cle].niveau) { vus[cle].niveau = niveau; vus[cle].avis = avis; } vus[cle].fois++; return; }
    var i = a.montre.lastIndexOf(b);
    vus[cle] = { role: a.role, avant: (a.role === 'lien' ? '' : a.local + '@') + (i > 0 ? a.montre.slice(0, i) : ''), coeur: i < 0 ? a.montre : b, apres: a.role === 'lien' ? a.reste.slice(0, 40) + (a.reste.length > 40 ? '…' : '') : '', avis: avis, niveau: niveau, off: off ? off.n : '', long: off ? off.long || 0 : 0, outil: outil, cache: a.cache ? 1 : 0, fois: 1, base: b, hote: a.hote };
    domaines.push(vus[cle]);
  });

  if (repondre) if (exp) if (base(repondre.hote) !== base(exp.hote)) signe('repondre', 2, 'La réponse partirait ailleurs', "Le message s'affiche au nom de « " + base(exp.hote) + " », mais votre réponse irait à « " + base(repondre.hote) + ' ».', "Ne répondez pas : écrivez vous-même à l'adresse que vous connaissez.", '');

  /* 3. Il se réclame d'une marque, mais aucune adresse n'est la sienne. */
  var utiles = domaines.filter(function (d) { return d.role !== 'adresse'; }), expediteur = utiles.filter(function (d) { return d.role === 'expediteur'; })[0] || null;
  if (utiles.length) if (reclamees.length) if (reclamees.length < 4) if (!utiles.some(function (d) { return parle.some(function (y) { return d.off === y.n ? true : chez(d.hote, y.o); }); })) if (!signes.some(function (s) { return /^(imite|gratuite|masque)$/.test(s.id); })) {
    var x0 = reclamees[0];
    signe('ailleurs', 2, 'Il parle au nom ' + de(x0.n) + ", mais ne mène pas chez " + x0.n, "Nous ne reconnaissons aucune adresse " + de(x0.n) + " dans ce message. Ce que nous y lisons : " + utiles.slice(0, 3).map(function (d) { return '« ' + d.base + ' »'; }).join(', ') + '.', x0.v || 'Tapez vous-même ' + x0.o[0] + '.', '');
  }
  /* Le site d'une commune ou d'un club peut être piraté : il ne rassure que si le message vient de là ou en parle. */
  var ailleurs = sans(occupe);
  domaines.forEach(function (d) {
    if (d.role !== 'lien') return;
    if (d.long) {
      var mots = [d.base.split('.')[0]].concat(sans(d.off).split(/[^a-z0-9]+/).filter(function (w) { return w.length > 4; }));
      d.tiers = (expediteur ? expediteur.base === d.base : false) ? 0 : (mots.some(function (w) { return w.length > 2 ? ailleurs.indexOf(w) >= 0 : false; }) ? 0 : 1);
    }
    if (chez(d.hote, RELAIS)) d.relais = expediteur ? (expediteur.off ? 1 : 0) : 0;
  });

  /* 4. Le texte, phrase par phrase. */
  var phrases = [], re = /[^\n.!?]+(?:[.!?](?!\s)[^\n.!?]*)*/g;
  while ((m = re.exec(plat)) !== null) { if (m[0].trim()) phrases.push([m.index, m[0]]); if (phrases.length > 1500) break; }
  var inconnus = domaines.filter(function (d) { return d.role === 'lien' ? (d.off ? d.tiers : !d.relais) : false; });
  var etrangers = inconnus.filter(function (d) { return d.off ? false : !d.outil; });
  /* Tout mène chez l'organisme lui-même : un rappel pressant y est normal, un code secret ne l'est toujours pas. */
  var chezLui = domaines.some(function (d) { return d.role === 'lien' ? d.off : false; }) ? (inconnus.length ? false : (expediteur ? !!expediteur.off : true)) : false, tus = [];
  if (chezLui) if (signes.some(function (s) { return s.p > 1; })) chezLui = false;
  REGLES.forEach(function (r) {
    var k, x;
    if (r.lien ? !(r.id === 'partage' ? etrangers : inconnus).length : false) return;
    var poids = chezLui ? (r.doux ? 0 : (expediteur ? Math.min(r.p, 2) : r.p)) : r.p;
    if (r.tout) { x = plat.match(r.tout); if (x ? (r.nie ? NEGATION.test(plat.slice(Math.max(plat.lastIndexOf('\n', x.index), plat.lastIndexOf('.', x.index), 0), x.index + x[0].length)) : false) : false) return; if (x) if (!poids) { tus.push(r); return; } if (x) signe(r.id, poids, r.ti, r.po, r.ve, extraire(texte, x.index, x[0].length, 0, texte.length)); if (x) repere(r.id, x.index, x.index + x[0].length); return; }
    for (k = 0; k < phrases.length; k++) {
      x = phrases[k][1].match(r.ph);
      if (!x) continue;
      if (r.nie ? NEGATION.test(phrases[k][1]) : false) continue;
      if (!poids) { tus.push(r); return; }
      signe(r.id, poids, r.ti, r.po, r.ve, extraire(texte, phrases[k][0] + x.index, x[0].length, phrases[k][0], phrases[k][0] + phrases[k][1].length));
      repere(r.id, phrases[k][0] + x.index, phrases[k][0] + x.index + x[0].length);
      break;
    }
  });
  if (signes.some(function (s) { return s.id === 'proche4'; })) signes = signes.filter(function (s) { return s.id !== 'proche'; });
  if (signes.some(function (s) { return s.id === 'fraiscolis'; })) signes = signes.filter(function (s) { return s.id !== 'impaye'; });
  if (tus.length) constats.push("Il insiste ou réclame, mais tous ses liens mènent " + 'au vrai domaine ' + de(domaines.filter(function (d) { return d.role === 'lien'; })[0].off) + ". De vrais rappels ressemblent à cela. Dans le doute, ouvrez l'app ou tapez l'adresse vous-même.");
  if (etrangers.length) {
    m = plat.match(/(cliqu|suive[rz]|suivre|ouvr(ir|ez)|consulte[rz]|ecoute[rz]|active[rz]|confirme[rz]|complete[rz]|introdui|demande[rz]|paye[rz]|regle[rz]|reglez|faites|annule[rz]|recevoir|recuperer|libere[rz]|telecharge[rz]|connecte[rz]|verifie[rz]|\bici\b|klik|bekijk|vraag|betaal|bevestig|\bhier\b|click|update|verify|\bhere\b)/);
    if (m) if (!coches.connu) if (!coches.inconnu) signe('agir', 1, 'Il mène à un nom inconnu', 'Le bouton ouvre « ' + etrangers[0].base + " ». Si ce nom ne vous dit rien, n'y allez pas.", '', '');
  }
  if (/[a-z][\u200b\u200c\u200d\u2060\ufeff][a-z]/i.test(texte)) signe('invisible', 2, 'Des caractères invisibles coupent les mots', "Ils ne se voient pas à l'écran. Ils servent à tromper les filtres antispam.", '', '');
  if (/[a-z][а-яѐ-џԁ]|[а-яѐ-џԁ][a-z]/i.test(texte)) signe('alphabet', 2, "Des lettres d'un autre alphabet se cachent dans les mots", "Elles ressemblent aux nôtres et servent à tromper les filtres antispam.", '', '');

  /* 5. Les comptes bancaires. */
  (texte.match(/\b[A-Z]{2}\d{2}(?: ?[A-Z0-9]{4}){2,7}(?: ?[A-Z0-9]{1,3})?\b/g) || []).forEach(function (t) {
    var iban = t.replace(/ /g, ''), pays = iban.slice(0, 2);
    if (pays === 'BE' ? false : !PAYS[pays]) return;
    if (pays === 'BE' ? iban.length !== 16 : iban.length < 15) return;
    var i = texte.indexOf(t), avant = signes.length;
    var fisc = parle.some(function (x) { return x.o.indexOf('myminfin.be') >= 0; });
    if (!ibanValide(iban)) signe('iban', 2, "Le numéro de compte n'est pas valide", 'Les deux chiffres de contrôle de cet IBAN ne correspondent pas au reste.', '', t);
    else if (fisc ? !/^BE\d\d6792/.test(iban) : false) signe('iban', 4, "Ce compte n'est pas celui du SPF Finances", 'Ses comptes ont tous la forme BE.. 6792 .... .... Celui-ci, non.', 'Payez seulement depuis MyMinfin.', t);
    else if (pays !== 'BE') signe('iban', 2, 'Le compte à créditer est à l\'étranger (' + PAYS[pays] + ')', "Rien d'interdit, mais un organisme belge se fait payer sur un compte belge. Certaines entreprises étrangères, elles, ont une bonne raison.", 'Comparez avec une ancienne facture, ou téléphonez.', t);
    if (signes.length > avant) repere('iban', i, i + t.length);
  });

  /* 6. Ce que seul le lecteur peut dire. */
  [
    ['inconnu', 3, 'Il mène à un nom que vous ne connaissez pas', "Un message qui mène chez un inconnu n'a pas à être ouvert.", ''],
    ['inattendu', 1, "Vous n'attendiez rien de cet expéditeur", "C'est la première question à se poser. Un message inattendu qui demande quelque chose mérite un doute."],
    ['secret', 4, 'Il demande un code, un mot de passe ou une carte', "Ni une banque, ni itsme, ni un service public ne demande un code par message.", "Ne donnez rien. Si c'est fait, appelez Fraudstop au 078 170 170."],
    ['presse', 2, 'Il vous presse', "L'urgence, la menace et le secret servent à vous faire agir avant de réfléchir.", "Laissez passer une heure. Rien d'honnête ne se perd en une heure."],
    ['compte', 3, 'Il donne un nouveau numéro de compte', "Une boîte e-mail piratée suffit pour glisser un autre IBAN dans une vraie facture.", "Appelez la personne au numéro que vous connaissez, avant de payer."],
    ['qr', 2, 'Il fait scanner un QR code', "Un QR code cache un lien que vous ne pouvez pas lire.", "Ne le scannez pas. Tapez vous-même l'adresse du site officiel."],
    ['piece', 2, "Il joint un fichier que vous n'attendiez pas", 'Même un PDF peut contenir un lien piégé ou un faux numéro de compte.', "Demandez à l'expéditeur, par un autre canal, s'il l'a bien envoyé."],
    ['payer', 2, 'Il veut un paiement', 'Le montant peut être juste et le compte faux.', "Comparez le numéro de compte avec une ancienne facture, ou téléphonez au numéro que vous connaissez."],
    ['programme', 4, "Il veut vous faire installer quelque chose", 'Un programme installé à la demande d\'un inconnu lui donne votre appareil.', "Refusez. Si c'est fait, coupez le wifi, puis appelez votre banque depuis un autre appareil."]
  ].forEach(function (c) { if (coches[c[0]]) signe(c[0], c[1], c[2], c[3], c[4] || '', ''); });

  signes.sort(function (a, b) { return b.p - a.p; });
  domaines.forEach(function (d) { if (!d.off) domaines.forEach(function (x) { if (x.base === d.base) if (x.niveau > d.niveau) { d.niveau = x.niveau; if (d.avis === 'Nom inconnu') d.avis = x.avis; } }); });
  domaines.sort(function (a, b) { return (b.role === 'expediteur' ? 9 : b.niveau) - (a.role === 'expediteur' ? 9 : a.niveau); });
  /* Les repères : le plus grave gagne quand deux se chevauchent. */
  var rang = {}, gardes = [];
  signes.forEach(function (x, i) { rang[x.id] = i + 1; });
  reperes = reperes.filter(function (x) { return rang[x.id]; });
  reperes.sort(function (a, b) { return rang[a.id] - rang[b.id]; });
  reperes.forEach(function (x) { if (x.f > x.d) if (!gardes.some(function (y) { return x.d < y.f ? x.f > y.d : false; })) gardes.push({ d: x.d, f: x.f, n: rang[x.id], p: signes[rang[x.id] - 1].p, vers: x.vers.trim() }); });
  gardes.sort(function (a, b) { return a.d - b.d; });
  var total = signes.reduce(function (s, x) { return s + x.p; }, 0), fort = signes.some(function (s) { return s.p >= 4; });
  if (total) if (!utiles.length) if (texte.trim()) constats.push("Ce que vous avez collé ne contient ni adresse d'expéditeur ni lien. Ajoutez-les si vous pouvez : c'est là que les arnaques se trahissent le plus.");
  utiles.forEach(function (d) {
    if (!d.off) return;
    if (d.role === 'expediteur') constats.push("L'adresse affichée est bien du domaine " + de(d.off) + ". Une adresse d'expéditeur peut toutefois se falsifier : le SPF Finances a déjà vu circuler de faux e-mails à sa propre adresse.");
  });
  /* « Arnaque » demande un signe sérieux, ou une adresse douteuse : une addition de petits indices n'est qu'un doute. */
  var serieux = signes.some(function (s) { return s.p >= 3 ? true : (s.p === 2 ? /^(imite|gratuite|masque|court|formulaire|heberge|assemblage|ailleurs|repondre|iban|lettres|invisible|alphabet)$/.test(s.id) : false); });
  var niveau = fort ? 3 : (total >= (serieux ? 5 : 8) ? 3 : (total >= 2 ? 2 : (total ? 1 : 0)));
  /* Rien de net, mais un nom que la loupe ne connaît pas : seul le lecteur peut répondre. */
  var question = '';
  if (niveau < 2) if (!coches.connu) domaines.forEach(function (d) { if (!question) if (!d.off) if (!d.outil) if (!d.relais) if (d.role === 'lien' ? true : (d.role === 'expediteur' ? !MESSAGERIES.test(d.hote) : false)) question = d.base; });
  return {
    niveau: niveau, question: question,
    total: total, signes: signes, domaines: domaines, constats: constats, texte: texte, reperes: gardes,
    vide: texte.trim() ? false : !signes.length,
    chezLui: chezLui ? domaines.filter(function (d) { return d.role === 'lien' ? d.off : false; })[0].off : '',
    marques: reclamees.concat(imitees).map(function (x) { return { n: x.n, site: x.o[0], v: x.v || '' }; })
  };
}
