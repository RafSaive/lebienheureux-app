/* Essais du moteur : node tests.js. Messages écrits pour l'essai, d'après les modèles décrits par Safeonweb,
   le SPF Finances et la presse belge. Attendu : 3 = arnaque probable, 2 = à vérifier, 0 ou 1 = rien de probant. */
var M = require('./charger')(process.argv[2]);
var rate = 0, n = 0;
function essai(nom, attendu, texte, liens, coches, signe) {
  var r = M.analyser(texte, liens, coches), ids = r.signes.map(function (s) { return s.id + ':' + s.p; }).join(' ');
  var bon = [].concat(attendu).indexOf(r.niveau) >= 0;
  if (signe) bon = bon ? r.signes.some(function (s) { return s.id === signe; }) : false;
  n++; if (!bon) rate++;
  if (!bon || process.env.TOUT) console.log((bon ? 'ok    ' : 'RATÉ  ') + nom + ' : niveau ' + r.niveau + ' (attendu ' + attendu + (signe ? ', signe ' + signe : '') + ') [' + ids + '] ' + r.domaines.map(function (d) { return d.avant + '|' + d.coeur + '|' + d.avis; }).join(' ; '));
}
function egal(nom, a, b) { n++; if (a !== b) { rate++; console.log('RATÉ  ' + nom + ' : ' + a + ' au lieu de ' + b); } }

egal('base simple', M.base('track.bpost.cloud'), 'bpost.cloud');
egal('base com.be', M.base('www.amazon.com.be'), 'amazon.com.be');
egal('base façade', M.base('bpost.be.suivi-colis.top'), 'suivi-colis.top');
egal('base co.uk', M.base('a.b.co.uk'), 'b.co.uk');
egal('base hébergeur', M.base('x.bpost-suivi.web.app'), 'bpost-suivi.web.app');
egal('leurre @', M.lireAdresse('https://bpost.be@evil.example/x').hote, 'evil.example');
egal('barre inversée', M.lireAdresse('https://evil.example\\@bpost.be').hote, 'evil.example');
egal('ip hexa', M.lireAdresse('http://0x7f000001.example').hote, '0x7f000001.example');
egal('un écart', M.unEcart('proxirnus', 'proximus'), false);
egal('un écart 2', M.unEcart('netflx', 'netflix'), true);
egal('inversion', M.unEcart('belfuis', 'belfius'), true);

/* ---------------- Arnaques ---------------- */
essai('colis bpost', 3, 'De : bpost <info@suivi-colis-be.top>\nObjet : Votre colis est en attente\n\nCher client,\n\nVotre colis n\'a pas pu être livré car les frais de livraison de 1,99 € n\'ont pas été réglés.\nPayez dans les 24 heures, sinon il sera retourné à l\'expéditeur.\n\nhttps://bpost.be.suivi-colis-be.top/payer?id=8841', null, null, 'imite');
essai('fisc QR', 3, "De : SPF Finances <remboursement@finances-be.info>\nSuite au traitement définitif de votre déclaration à l'impôt des personnes physiques pour l'exercice d'imposition 2026, vous bénéficiez d'un remboursement.\nMontant remboursable : 387,45 €.\nPour garantir le bon déroulement du reversement, nous vous invitons à vérifier l'exactitude de vos données bancaires en scannant le QR code ci-dessous.", null, null, 'qr');
essai('itsme', 3, "Bonjour,\nVotre compte itsme expire aujourd'hui. Pour continuer à l'utiliser, réactivez itsme via ce lien : https://itsme-reactivation.click/be", null, null, 'itsme');
essai('banque code', 3, "Belfius : une connexion inhabituelle a été détectée. Confirmez votre identité avec le code du lecteur de carte sur https://belfius-secure.web.app", null, null, 'secret');
essai('mutualité', 3, "Mutualité chrétienne\nVous avez droit à un remboursement de 214,60 €. Cliquez ici pour confirmer vos coordonnées bancaires avant le 31 décembre, sous peine de perdre l'accès à nos services.");
essai('facture IBAN', [2, 3], "Bonjour Rafaël,\nVoici la facture de décembre, comme convenu. Attention, nous avons changé de banque : merci de payer sur notre nouveau numéro de compte LT12 1000 0111 0100 1000.\nBien à vous,\nMarc", null, null, 'compte');
essai('police', 3, "CONVOCATION OFFICIELLE\nJe suis le commissaire général de la Police fédérale, chef d'Europol. Vous faites l'objet de poursuites pour pédopornographie, exhibition et cyberpornographie. Répondez sous 48 heures à cette adresse : direction.europol@gmail.com", null, null, 'convocation');
essai('chantage', 3, "J'ai piraté votre ordinateur et votre webcam vous a filmé. Envoyez 900 € en bitcoin à cette adresse. Ne prévenez pas la police.", null, null, 'chantage');
essai('patron', [2, 3], "Bonjour Sophie, je suis en réunion et j'ai besoin d'un service rapide. Peux-tu acheter 5 cartes cadeaux Apple de 100 € et m'envoyer une photo des codes ? N'en parle à personne, c'est une surprise.", null, null, 'cadeau');
essai('enfant', [2, 3], "Coucou maman, mon gsm est cassé, voici mon nouveau numéro : +32 470 00 00 00. Tu peux m'écrire sur WhatsApp ?", null, null, 'proche');
essai('microsoft', 3, "Votre mot de passe Microsoft expire dans 24 heures. Confirmez votre mot de passe : https://login.rnicrosoft.example/verify", null, null, 'imite');
essai('néerlandais', 3, "Geachte klant,\nUw rekening wordt geblokkeerd. Bevestig uw kaartnummer binnen 24 uur via https://kbc-touch.online/login", null, null, 'secret');
essai('anglais', [2, 3], "Dear customer, your Netflix account has been suspended. Update your payment details within 48 hours: http://netflix-billing.example/login");
essai('ClickFix', 3, "Pour prouver que vous n'êtes pas un robot : appuyez sur Windows + R, puis collez la commande et validez.", null, null, 'programme');
essai('pièce html', [2, 3], "Bonjour, veuillez trouver votre facture impayée en pièce jointe : facture_8812.html. Dernier rappel.", null, null, 'piece');
essai('emploi', [2, 3], "Bonjour, je recrute pour un travail à domicile, 80 à 250 € par jour. Contactez-moi sur WhatsApp.", null, null, 'facile');
essai('fisc mauvais compte', 3, "SPF Finances. Il vous reste 142,10 € à payer. Versez cette somme sur le compte BE71 0961 2345 6769.", null, null, 'iban');
essai('gmail au nom de', [2, 3], "De : Proximus Service Client <proximus.facture@gmail.com>\nVotre facture est disponible.", null, null, 'gratuite');
essai('lien masqué', 3, 'Bonjour, consultez votre document sur www.belfius.be', [{ texte: 'www.belfius.be', href: 'https://client-acces.example/b' }], null, 'masque');
essai('leurre arobase', 3, 'Votre document : https://www.belfius.be@client-acces.example/doc', null, null, 'leurre');
essai('homoglyphe', 3, 'Connectez-vous sur https://bеlfius.be/login', null, null, 'imite');
essai('une lettre près', [2, 3], 'https://www.proximuss.be/facture', null, null, 'imite');
essai('bp0st', 3, 'https://bp0st.be/colis', null, null, 'imite');
essai('adresse IP', 3, 'http://185.12.14.9/bpost/login', null, null, 'ip');
essai('safelinks', 3, 'Votre colis', [{ texte: 'Suivre', href: 'https://eur02.safelinks.protection.outlook.com/?url=https%3A%2F%2Fbpost.be.colis-info.example%2Fpay&data=05' }], null, 'imite');
essai('détour Google', 3, 'https://www.google.com/url?q=https://bpost.be.colis-info.example/pay&sa=D', null, null, 'detour');
essai('en-tête DMARC', 3, 'Return-Path: <x@y.example>\nAuthentication-Results: mx.google.com;\n       spf=softfail smtp.mailfrom=y.example;\n       dmarc=fail (p=NONE) header.from=minfin.fed.be\nFrom: SPF Finances <info@minfin.fed.be>\nTo: vous@skynet.be\nSubject: Rappel\n\nBonjour, il vous reste un montant à payer.', null, null, 'dmarc');
essai('réponse ailleurs', [2, 3], 'De : Direction <direction@entreprise.be>\nRépondre à : direction@entreprise-be.example\n\nMerci de traiter ce virement.', null, null, 'repondre');
essai('cases seules, code', 3, '', null, { secret: 1 });
essai('cases seules, deux', 2, '', null, { presse: 1, inattendu: 1 });
essai('lien coupé', 3, 'Regardez\nhttps://bpost.be-suivi.example\nmerci', null, null, 'imite');
essai('majuscules', 3, 'HTTPS://BPOST.BE.COLIS-INFO.EXAMPLE/PAY', null, null, 'imite');

/* ---------------- Messages honnêtes : jamais « arnaque probable » ---------------- */
essai('vrai bpost', [0, 1], "De : bpost <noreply@communication.bpost.be>\nObjet : Votre colis arrive\n\nBonjour,\nVotre colis sera livré ce mardi entre 9 h et 12 h. Suivez-le sur https://track.bpost.cloud/btr/web/#/search?itemCode=3232\nL'équipe bpost");
essai('vrai fisc', [0, 1], "De : SPF Finances <noreply@news.minfin.fed.be>\nUn nouveau document est disponible dans MyMinfin. Connectez-vous à MyMinfin en tapant l'adresse dans votre navigateur. Nous ne demandons jamais vos données bancaires par e-mail.");
essai('code reçu', [0, 1], "Votre code de vérification est 482913. Ne le communiquez jamais à personne, même à un employé de la banque.");
essai('commande', [0, 1], "De : Coolblue <noreply@coolblue.be>\nMerci pour votre commande ! Votre paquet part ce soir et sera livré dans 2 jours. Suivre ma commande : https://www.coolblue.be/fr/mon-compte");
essai('ami', 0, "Salut Marc, on se voit samedi pour le resto ? J'ai réservé pour 19 h. Appelle-moi si tu es en retard. Bises, Julien");
essai('facture normale', [0, 1], "Bonjour,\nVeuillez trouver en annexe la facture 2026-118 de 242,00 €, payable à 30 jours sur le compte BE68 5390 0754 7034.\nBien à vous,\nMenuiserie Lambert\ninfo@menuiserie-lambert.be");
essai('mot de passe oublié', [0, 1, 2], "De : Netflix <info@account.netflix.com>\nVous avez demandé à réinitialiser votre mot de passe. Cliquez sur le bouton ci-dessous. Si vous n'êtes pas à l'origine de cette demande, ignorez ce message.\nhttps://www.netflix.com/password?g=1");
essai('lettre du journal', [0, 1, 2], "De : Le Réveil <reveil@lebienheureux.be>\nProximus piraté, DIGI offre la 5G illimitée, bpost en grève : tout est dans l'édition. À lire sur https://lebienheureux.be/2026/12/proximus-site-pirate-donnees-clients-faux-appels/ et https://lebienheureux.be/labo/");
essai('école', [0, 1], "Chers parents,\nLa réunion aura lieu le jeudi 14 janvier à 18 h 30. Merci de confirmer votre présence avant le 10 janvier en répondant à cet e-mail.\nLa direction\nsecretariat@ecole-saint-joseph.be");
essai('médecin', [0, 1], "Rappel : vous avez rendez-vous avec le Dr Dupont demain à 10 h. En cas d'empêchement, prévenez-nous au 04 000 00 00.");
essai('KBC, domaine surprenant mais vrai', [0, 1], "De : KBC <info@mail-kbc.be>\nVos relevés sont disponibles dans KBC Mobile.");
essai('Solidaris', [0, 1], "De : Solidaris <communication@com.solidaris.be>\nDécouvrez nos avantages sur https://www.solidaris-wallonie.be/avantages");
essai('SNCB', [0, 1], "De : SNCB <noreply@communication.belgianrail.be>\nVotre billet est en annexe. Présentez le QR code au contrôleur. https://www.belgiantrain.be");
essai('lien officiel seul', 0, 'https://www.belfius.be/retail/fr/index.aspx');
essai('adresse officielle seule', 0, 'noreply@bpost.be');
essai('lettre avec compteur de clics', [0, 1, 2], 'De : Coolblue <info@mail.coolblue.be>\nNos offres sont sur coolblue.be', [{ texte: 'coolblue.be', href: 'https://coolblue.us1.list-manage.com/track/click?u=1' }]);
essai('mots proches', [0, 1], 'Vu sur https://www.pineapple.be et https://www.boxing.be et https://www.oranges.be');
essai('ponctuation collée', 0, "Je suis arrivé hier.Merci pour tout.On se voit lundi.");
essai('vide', 0, '');

/* Pièges publiés par bpost, et ses vraies adresses inattendues. */
essai('bpost, faux avec tirets', [2, 3], 'noreply@news-mail-bpost.be', null, null, 'imite');
essai('bpost, faux chez gmail.com', 3, 'mail@news-mail.bpost.be.gmail.com', null, null, 'imite');
essai('bpost, vraie adresse', 0, 'mail@news-mail.bpost.be');
essai('bpost, vrai lien chez Microsoft', 0, 'De : bpost <noreply@bpost.be>\nVotre avis nous intéresse : https://public-eur.mkt.dynamics.com/api/orgs/bc7e9d15/r/abc');
essai('banque qui met en garde', [0, 1], 'De : ING <info@ing.be>\nING ne vous demandera jamais votre code PIN. En cas de doute, appelez Fraudstop au 078 170 170.');
essai('itsme, vrai avis', [0, 1], "De : itsme <noreply@itsme-id.com>\nVous avez activé itsme sur un nouvel appareil. Si ce n'est pas vous, bloquez votre compte depuis notre site itsme-id.com.");
essai('syndic', [0, 1], 'Le solde de 312,88 € est à verser sous 30 jours.\nsyndic@dumont-gestion.be');
essai('faux dépannage', 3, 'ALERTE : votre ordinateur est infecté par 5 virus. Appelez immédiatement le support Microsoft au 0800 00 000.', null, null, 'support');
essai('ONSS', [2, 3], 'Office national de sécurité sociale. Merci de régulariser : https://onss-cotisations.example/dossier', null, null, 'imite');
essai('lien inconnu, sans signe', 0, 'Bonjour, il nous manque un document : https://espace-renovation.example/depot');

/* Un texte énorme ne doit pas bloquer la page. */
var long = '', k; for (k = 0; k < 6000; k++) long += ['compte ', 'police ', 'webcam ', 'a.b-c@d', '. ', 'https://x', '100 € ', '\n'][k * 7 % 8];
var t0 = Date.now(); M.analyser(long); M.analyser(new Array(60000).join('a')); M.analyser(new Array(30000).join('a.')); M.analyser(new Array(9000).join('police ')); var dt = Date.now() - t0;
n++; if (dt > 1500) { rate++; console.log('RATÉ  lenteur : ' + dt + ' ms'); } else console.log('texte énorme : ' + dt + ' ms');
console.log((n - rate) + ' essais réussis sur ' + n);
process.exit(rate ? 1 : 0);
