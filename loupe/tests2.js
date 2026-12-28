/* Deuxième jeu, écrit après le moteur et sans le retoucher entre-temps : sert à mesurer, pas à régler. */
var A = require('./charger')(process.argv[2]).analyser;

var H = {
'rappel de facture Proximus': "De : Proximus <noreply@billing.proximus.be>\nObjet : Rappel : votre facture de novembre\nBonjour Rafael,\nSauf erreur de notre part, votre facture de 64,99 € échue le 12/12/2026 n'a pas encore été payée. Merci de régler ce montant avant le 05/01/2027 dans MyProximus. Sans paiement, des frais supplémentaires de 10 € seront portés en compte.\nhttps://www.proximus.be/myproximus",
'droits de douane DHL (vrai)': "De : DHL Express <noreply@dhl.com>\nVotre envoi 4482 est arrivé en Belgique. Des droits de douane de 23,40 € sont dus. Réglez-les avant la livraison sur https://www.dhl.com/be-fr/",
'nouvelle connexion Google': "De : Google <no-reply@accounts.google.com>\nNouvelle connexion sur iPhone\nNous avons détecté une nouvelle connexion à votre compte Google. S'il s'agissait de vous, vous n'avez rien à faire. Sinon, vérifiez l'activité : https://myaccount.google.com/notifications",
'abonnement presse': "De : Le Soir <abonnements@lesoir.be>\nVotre abonnement se termine le 31 janvier. Renouvelez-le en quelques clics : https://www.lesoir.be/abonnement. Offre valable jusqu'au 15 janvier.",
'commune': "La Ville de Liège vous informe que votre carte d'identité électronique arrive à échéance le 14 mars 2027. Prenez rendez-vous sur www.liege.be ou au 04 221 80 00.",
'banque prudente': "De : ING <info@ing.be>\nING ne vous demandera jamais votre code PIN, votre numéro de carte ou un code de lecteur. En cas de doute, appelez Fraudstop au 078 170 170.",
'dentiste': "Rappel de votre rendez-vous chez Dentalia le 04/01 à 9 h 15. Merci d'annuler au moins 24 heures à l'avance.",
'club de sport': "Salut à tous, le tournoi est avancé à samedi. Confirmez-moi votre présence d'urgence, il me manque deux joueurs ! Cotisation à verser sur BE68 5390 0754 7034. Karim",
'syndic': "Madame, Monsieur,\nVeuillez trouver en annexe le décompte de charges 2026. Le solde de 312,88 € est à verser sous 30 jours.\nSyndic Dumont, syndic@dumont-gestion.be",
'Airbnb': "De : Airbnb <automated@airbnb.com>\nVotre code de confirmation est HMXJ3K. Consultez votre itinéraire : https://www.airbnb.be/trips",
'collègue': "Hello Sophie, peux-tu relire le contrat avant midi ? Le client attend. Le fichier est sur le partage habituel. Merci, Anne",
'Vinted vendu': "De : Vinted <no-reply@vinted.be>\nVotre article est vendu ! Envoyez-le dans les 5 jours. Le bordereau est dans l'app.",
'itsme légitime': "De : itsme <noreply@itsme-id.com>\nVous avez activé itsme sur un nouvel appareil. Si ce n'est pas vous, bloquez votre compte depuis notre site itsme-id.com.",
'mutualité courrier': "De : Mutualité chrétienne <info@mc.be>\nVotre remboursement de 26,40 € a été versé sur votre compte. Le détail est dans Ma MC, sur www.mc.be.",
};
var S = {
'ONSS': "Office national de sécurité sociale\nMadame, Monsieur, suite à un contrôle, votre entreprise présente un arriéré de cotisations de 1.284,00 €. Merci de régulariser la situation en consultant le document : https://onss-cotisations.example/dossier",
'watergroep nl': "Beste klant, uw factuur is nog niet betaald. Betaal vandaag nog om afsluiting te vermijden: https://betaling-water.top/f",
'argenta app': "Argenta : votre application n'est plus à jour. Mettez-la à jour avant le 30/12 pour garder l'accès à vos comptes : https://argenta-app.example",
'mypension': "Le montant de votre future pension est disponible. Consultez-le dès à présent : mypension-be.info/dossier",
'mondial relay': "Mondial Relay : vous étiez absent. Planifiez une nouvelle livraison dans un délai de 12 heures : https://mondiaI-relay.example/rdv",
'faux conseiller': "Bonjour, ici le service fraude de votre banque. Un virement de 2.400 € est en attente. Pour le bloquer, communiquez-nous le code qui s'affiche sur votre lecteur de carte.",
'PC infecté': "ALERTE : votre ordinateur est infecté par 5 virus. Appelez immédiatement le support Microsoft au 0800 00 000. Ne redémarrez pas.",
'2ememain acheteur': "Bonjour, je suis intéressé par votre vélo. Je passe par le service de livraison bpost, vous recevrez l'argent en remplissant ce formulaire avec votre carte : https://bpost-paiement.example/recevoir",
'amende': "SPF Justice. Amende routière impayée de 58 €. Réglez avant ce soir pour éviter une majoration : https://justonweb-paiement.example",
'notaire héritage': "Je suis maître Lambert, notaire à Genève. Vous êtes bénéficiaire d'une succession de 4,5 millions d'euros. Merci de me répondre en toute discrétion.",
'texte neutre avec mauvais lien': "Bonjour, votre relevé de décembre est prêt. https://be1fius.example/releve",
'RH': "De : Ressources humaines <rh@entreprise-paie.example>\nBonjour, suite à la mise à jour de notre outil de paie, merci de confirmer vos coordonnées bancaires avant vendredi pour recevoir votre salaire.",
'zoom': "Vous êtes invité à une réunion. Votre version de Zoom est obsolète : téléchargez l'application de mise à jour ici : https://zoom-maj.example/setup.exe",
'sans signe (IA, poli)': "Bonjour Rafael,\nNous avons bien reçu votre dossier de rénovation. Il nous manque un document pour le finaliser. Pourriez-vous le déposer sur votre espace ? https://espace-renovation.example/depot\nCordialement, Claire Dubois",
};
var k, r;
console.log('HONNÊTES'); for (k in H) { r = A(H[k]); console.log(' ' + r.niveau + '  ' + k + '  [' + r.signes.map(function (s) { return s.id + s.p; }).join(' ') + ']'); }
console.log('ARNAQUES'); for (k in S) { r = A(S[k]); console.log(' ' + r.niveau + '  ' + k + '  [' + r.signes.map(function (s) { return s.id + s.p; }).join(' ') + ']'); }
