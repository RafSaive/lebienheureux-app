/* Série de contrôle : 25 arnaques et 25 messages honnêtes écrits APRÈS le réglage du moteur, passés une seule fois avant toute retouche. */
var analyser = require('./charger')(process.argv[2]).analyser;
function l(h, t) { return [{ texte: t || 'ici', href: h }]; }
var A = {
'Card Stop appel': ["Card Stop : votre carte Maestro sera désactivée ce soir. Un conseiller vous contactera par téléphone, gardez votre lecteur de carte à portée de main."],
'ING sms': ["ING : un nouvel appareil a été lié à votre compte. Ce n'est pas vous ? Annulez via https://ing-annuler-appareil.example"],
'Netflix': ["De : Netflix <info@mailer-stream.example>\nNous n'avons pas pu traiter votre dernier paiement. Mettez à jour votre moyen de paiement sous 48 heures pour continuer à regarder.\nMettre à jour", l('https://mailer-stream.example/p', 'Mettre à jour')],
'DHL sms': ["DHL: uw pakket wacht op betaling van 2,99 euro invoerrechten. Betaal hier: dhl-betaling.example/be"],
'police': ["De : Police fédérale <commissaire.dupont@gmail.com>\nVous faites l'objet de poursuites judiciaires pour consultation de sites interdits. Répondez sous 72 heures en joignant vos justifications."],
'maman': ["Coucou maman, mon téléphone est tombé dans l'eau, voici mon nouveau numéro. Tu peux m'écrire sur WhatsApp ? J'ai une facture à payer et je n'ai plus accès à mon app bancaire."],
'facebook marketplace': ["Bonjour, je prends la table. J'ai payé via bpost, il vous suffit d'entrer les données de votre carte pour recevoir l'argent : https://bpost-verkoop.example/ontvang"],
'loyer': ["Bonjour, l'appartement est toujours libre mais je travaille à l'étranger. Versez la garantie de deux mois sur ce compte et je vous envoie les clés par DHL : LT12 1000 0111 0100 1000"],
'sextorsion': ["J'ai installé un logiciel espion sur votre ordinateur et je vous ai filmé. Envoyez 1200 euros en bitcoin dans les 50 heures ou j'envoie la vidéo à tous vos contacts."],
'emploi': ["Bonjour, nous avons vu votre CV. Travail à domicile, 30 minutes par jour, 250 euros par jour. Contactez-nous sur WhatsApp au +44 7700 900123."],
'luminus': ["De : Luminus <service@energie-clients.example>\nSuite à une erreur de calcul, nous vous devons 214,60 €. Indiquez le compte à créditer dans votre espace client.", l('https://energie-clients.example/r', 'Mon espace client')],
'parking QR': ["Stationnement : réglez votre redevance en scannant le QR code apposé sur l'horodateur."],
'fausse facture fournisseur': ["Bonjour, suite à un audit, nos coordonnées bancaires ont changé. Merci d'utiliser désormais ce nouvel IBAN pour la facture 2231."],
'Microsoft 365': ["De : Admin <it-support@office-portal.example>\nVotre mot de passe expire aujourd'hui. Conservez le même mot de passe en cliquant ci-dessous.", l('https://office-portal.example/keep', 'Garder mon mot de passe')],
'loterie': ["Félicitations ! Votre adresse a été tirée au sort. Vous gagnez un bon d'achat Delhaize de 500 €. Répondez à 3 questions pour le recevoir : https://delhaize-gagnants.example"],
'taxe voiture': ["Votre taxe de circulation n'a pas été payée. Pour éviter l'immobilisation du véhicule, réglez 148,20 € : wallonie-taxe.example"],
'Vinted': ["Vinted : votre article a été vendu ! Pour recevoir votre paiement, confirmez votre carte bancaire : https://vinted-paiement.example/be"],
'Apple': ["Apple : votre achat de 899 € (iPhone) a été validé. Si vous n'êtes pas à l'origine de cet achat, appelez immédiatement le 02 808 00 00."],
'Steam ami': ["hey, j'ai signalé ton compte par erreur, le support dit que tu dois lui parler sinon il sera banni. Ajoute-le sur Discord"],
'héritage': ["Dear friend, I am the lawyer of a late client who left 8.4 million dollars. As you share the same surname, I propose to share it with you."],
'crypto celeb': ["Découvrez la plateforme qui affole les banques belges : 250 € investis, 4 000 € après un mois. Inscrivez-vous avant la fermeture : https://invest-plus.example"],
'captcha': ["Pour prouver que vous n'êtes pas un robot, appuyez sur Windows + R, puis Ctrl + V et Entrée."],
'mutualité': ["Solidaris : votre remboursement de 86,40 € est en attente. Identifiez-vous avec itsme pour le recevoir : https://solidaris-remboursement.example"],
'collègue lien': ["Salut, regarde ce que j'ai trouvé sur toi, c'est toi sur cette vidéo ? https://vid-look.example/9a"],
'association': ["Bonjour, les inscriptions à la journée découverte sont ouvertes. Les places partent vite : https://journee-decouverte.example/inscription"]
};
var H = {
'boulanger': ["Bonjour, votre bûche est prête, vous pouvez passer la chercher jeudi entre 8 h et 13 h. Il reste 12 € à régler au comptoir."],
'école': ["De : Direction <direction@ecole-saint-joseph.be>\nChers parents, la rentrée a lieu le lundi 4 janvier. Le bulletin est à rendre signé. Bonnes fêtes à tous."],
'club cotisation': ["De : Secrétariat <info@tennisclubembourg.be>\nBonjour, la cotisation 2027 est de 180 €. Vous pouvez la payer sur le compte BE68 5390 0754 7034 avec votre nom en communication. L'inscription aux cours se fait sur https://www.tennisclubembourg.be/cours"],
'plombier': ["Bonjour, comme convenu, je viens mardi à 9 h pour le chauffe-eau. Prévoyez un accès à la cave. Devis de 340 € TVAC. Marc"],
'médecin': ["Votre rendez-vous chez le Dr Lambert est fixé au 7 janvier à 10 h 15. En cas d'empêchement, prévenez-nous au 04 222 11 00."],
'newsletter musée': ["De : La Boverie <newsletter@laboverie.com>\nL'exposition se termine le 17 janvier. Réservez vos billets en ligne : https://www.laboverie.com/billets"],
'Colruyt': ["De : Colruyt <no-reply@colruyt.be>\nVotre réservation Collect&Go est prête. Venez la chercher entre 16 h et 18 h.\nhttps://www.collectandgo.be"],
'bpost réel': ["bpost : votre colis arrive mercredi. Suivez-le sur https://track.bpost.cloud/btr/web"],
'KBC': ["De : KBC <info@mail.kbc.be>\nVos extraits de compte de décembre sont disponibles dans KBC Mobile."],
'banque prévention': ["De : BNP Paribas Fortis <info@bnpparibasfortis.com>\nNous ne vous demanderons jamais vos codes par téléphone, par e-mail ou par SMS. En cas de doute, appelez Fraudstop au 078 170 170."],
'ami lien': ["Regarde cet article, il va te plaire : https://www.lesoir.be/123456/article/sciences"],
'maman vraie': ["Coucou maman, on arrive vers 18 h avec les enfants. Tu veux qu'on apporte le dessert ?"],
'ami rembourse': ["Salut, tu peux me rembourser les 25 € du resto quand tu as une minute ? Pas pressé. Mon compte n'a pas changé."],
'syndic': ["De : Syndic Meuse <gestion@syndicmeuse.be>\nL'assemblée générale se tiendra le 21 janvier à 18 h 30. Vous trouverez l'ordre du jour et le décompte des charges en pièce jointe."],
'employeur': ["Bonjour à tous, les fiches de paie de décembre sont disponibles dans l'intranet. Les congés 2027 sont à encoder avant le 31 janvier. Les RH"],
'Digi': ["DIGI : vous avez utilisé 80 % de votre volume de données. Il se renouvelle le 1er janvier."],
'itsme': ["De : itsme <noreply@itsme-id.com>\nVous avez confirmé une connexion à Mon Dossier le 27 décembre à 10 h 02."],
'commune': ["De : Ville de Liège <etatcivil@liege.be>\nVotre nouvelle carte d'identité est arrivée. Présentez-vous au guichet avec votre ancienne carte et vos codes PIN et PUK reçus par courrier."],
'bibliothèque': ["Vos trois livres sont à rendre pour le 8 janvier. Prolongez-les sur https://www.bibliotheques-liege.be"],
'airline': ["De : Brussels Airlines <no-reply@brusselsairlines.com>\nVotre vol SN3601 est confirmé. L'enregistrement ouvre 24 heures avant le départ."],
'boutique en ligne': ["De : Maison Lemaire <commande@maisonlemaire.be>\nMerci pour votre commande 10284. Nous l'expédions lundi. Suivi : https://www.maisonlemaire.be/suivi/10284"],
'asbl don': ["De : Natagora <info@natagora.be>\nMerci pour votre don de 40 €. Votre attestation fiscale vous parviendra en février."],
'garage': ["Bonjour, votre voiture est prête. Le montant s'élève à 286,50 €, payable par carte à la reprise. Garage Dumont, 04 344 55 66"],
'nl vriend': ["Hoi, zullen we zaterdag om 14 uur afspreken aan het station? Ik breng de foto's mee."],
'mutualité vraie': ["De : Solidaris <info@com.solidaris.be>\nVotre remboursement de 26,40 € a été versé sur votre compte. Le détail est dans l'e-Mut."]
};
function passe(t, L) { var c = {}; console.log(t); Object.keys(L).forEach(function (k) { var r = analyser(L[k][0], L[k][1] || [], {}); var v = r.niveau === 3 ? 'arnaque' : r.niveau === 2 ? 'à vérifier' : r.question ? 'question' : 'rien'; c[v] = (c[v] || 0) + 1; console.log('  ' + (v + '          ').slice(0, 11) + k + ' [' + r.signes.map(function (s) { return s.id + s.p; }).join(' ') + ']'); }); console.log('  => ' + JSON.stringify(c)); }
passe('ARNAQUES', A); passe('HONNÊTES', H);
