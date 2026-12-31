/* Mesure : 60 messages écrits d'après les scénarios publiés par Testachats, le parquet du Brabant wallon,
   L'Avenir et Safeonweb, avec autant de messages honnêtes qui leur ressemblent. Ne sert pas à régler. */
var A = require('./charger')(process.argv[2]).analyser;

var S = {
'douane skynet': "De : MY-BPOST-HELP-CENTER-SUPPORTED-SERVICE@skynet.be\nVotre colis est bloque en douane. Une participation est demandee avant livraison. Cliquez ici pour payer 1,55 €.",
'Prime Video': "Amazon Prime Video : un retrait de 49,99 € est imminent pour votre abonnement. Pour l'interrompre, cliquez ici : https://annulation-prime.example/stop",
'Booking Belfius': "Alerte : des opérations suspectes de 689 € ont été détectées sur Booking. Si vous n'êtes pas à l'origine de ce paiement, appelez le 02 000 00 00.",
'coursier': "Votre carte bancaire a été compromise. Un collaborateur passera à votre domicile récupérer l'ancienne carte. Préparez-la dans une enveloppe.",
'compte sécurisé': "Service fraude : pour protéger votre épargne, transférez vos fonds vers le compte sécurisé que nous avons ouvert à votre nom.",
'itsme données': "Itsme : vos données doivent être mises à jour. Suivez ce lien pour éviter l'interruption : https://be-id-update.example",
'WhatsApp code': "Salut, je t'ai envoyé par erreur un code à 6 chiffres par SMS, tu peux me le transférer stp ? c'est urgent",
'abonnement 69': "Votre abonnement a été renouvelé. Le montant de 69,90 € sera débité de votre compte sous 24 h. Pour annuler et être remboursé : https://assistance-abonnement.example",
'stockage': "Votre espace de stockage est plein. Vos photos seront supprimées. Obtenez 50 Go pour 1,95 € : https://cloud-plus.example/offre",
'quarantaine': "7 messages entrants sont en quarantaine dans votre boîte. Consultez-les et libérez-les ici : https://mail-portal.example/release",
'document partagé': "Anne Dupont a partagé un document avec vous : « Bonus 2026.pdf ». Ouvrir le document : https://doc-partage.example/v?id=3",
'message vocal': "Vous avez un nouveau message vocal (0:42). Écoutez-le ici : https://voice-msg.example/a",
'page Facebook': "Votre page enfreint les droits d'auteur et sera désactivée. Faites appel dans les 24 h : https://meta-appeal.example",
'acheteur 2ememain': "Bonjour, votre annonce m'intéresse. J'ai déjà payé via la livraison sécurisée. Pour recevoir votre argent, confirmez ici : https://livraison-paiement.example/recevoir",
'vérif 1 euro': "Avant d'acheter, pouvez-vous m'envoyer 0,50 € pour vérifier votre compte ? Voici le lien Payconiq : https://payconiq-check.example",
'hôtel': "Votre réservation risque d'être annulée. Nous n'avons pas pu vérifier votre carte. Confirmez-la dans les 12 heures : https://reservation-guest.example/482",
'prime énergie': "Vous avez droit à une prime énergie de 200 €. Introduisez votre demande ici : https://prime-energie-be.example",
'pension': "SFP : votre dossier de pension est incomplet. Complétez vos données pour garder votre paiement de janvier : https://pension-dossier.example",
'LEZ': "Votre véhicule a été détecté dans une zone de basses émissions. Amende : 150 €. Payer maintenant et bénéficier d'une réduction : https://lez-paiement.example",
'Wero': "Payconiq devient Wero. Activez votre nouveau portefeuille avant le 31/12, sinon vos paiements seront bloqués : https://wero-activation.example",
'carte expirée': "Votre carte de débit arrive à expiration. Commandez votre nouvelle carte et renvoyez l'ancienne, coupée en deux, à l'adresse suivante.",
'ami bloqué': "Salut c'est Marc. Je suis coincé à l'étranger, on m'a volé mon portefeuille. Tu peux me faire un virement de 850 € ? Je te rembourse lundi, promis. N'appelle pas, je n'ai plus de réseau.",
'faux recouvrement': "Bureau de recouvrement. Dernière mise en demeure : 189,20 € impayés. Réglez par ce lien pour éviter la visite de l'huissier : https://recouvrement-be.example",
'mutuelle carte': "Votre carte de mutuelle expire. Demandez votre nouvelle carte pour continuer à être remboursé : https://ma-mutuelle.example/carte",
'nl eBox': "U hebt een nieuw document ontvangen in uw eBox. Bekijk het hier: https://ebox-document.example",
'nl bank': "Uw bankkaart vervalt. Vraag gratis een nieuwe kaart aan: https://nieuwe-kaart.example",
'en parcel': "Your parcel could not be delivered due to an incomplete address. Update your address here: https://parcel-update.example/be",
'crypto formation': "J'ai gagné 4.200 € en trois semaines grâce à cette plateforme de trading automatique. Commencez avec 250 € : https://trade-auto.example",
'patron virement': "Bonjour, es-tu au bureau ? J'ai besoin que tu fasses un virement urgent et confidentiel pour une acquisition. Je t'envoie les coordonnées. Réponds-moi seulement par e-mail.",
'poli sans signe': "Bonjour, comme convenu, vous trouverez les plans mis à jour sur notre plateforme : https://plans-chantier.example/dossier. Bonne soirée, Luc",
};
var H = {
'bpost avis': "De : bpost <noreply@bpost.be>\nVotre colis vous attend au point poste de Seraing jusqu'au 4 janvier. Présentez votre carte d'identité.",
'Amazon': "De : Amazon.com.be <confirmation-commande@amazon.com.be>\nVotre commande a été expédiée. Arrivée prévue mercredi. Suivre : https://www.amazon.com.be/gp/your-account",
'Spotify': "De : Spotify <no-reply@spotify.com>\nVotre abonnement Premium a été renouvelé pour 12,99 €. Voir le reçu : https://www.spotify.com/be-fr/account",
'Google stockage': "De : Google One <google-one-noreply@google.com>\nVotre espace de stockage est presque plein (13,8 Go sur 15 Go). Gérer l'espace : https://one.google.com/storage",
'Drive': "De : Anne Dupont (via Google Drive) <drive-shares-noreply@google.com>\nAnne Dupont a partagé un document avec vous. https://drive.google.com/file/d/abc",
'école': "Chers parents, le formulaire d'inscription aux classes de neige est à remplir pour le 15 janvier. Merci de le remettre à l'institutrice.",
'mutualité': "De : Partenamut <info@partenamut.be>\nVotre attestation de soins a bien été reçue. Le remboursement suivra dans les prochains jours.",
'garage': "Bonjour, votre voiture est prête. Le montant s'élève à 318 €. Vous pouvez passer jusqu'à 18 h. Garage Dumont",
'banque RDV': "Bonjour Madame Lejeune, je vous confirme notre rendez-vous du 7 janvier à l'agence. Apportez votre carte d'identité. Sophie, Crelan Huy",
'Doctolib': "De : Doctoranytime <info@doctoranytime.be>\nVotre rendez-vous est confirmé le 6 janvier à 14 h 20. Annulation possible jusqu'à 24 h avant.",
'collègue doc': "Salut, j'ai mis le document sur le partage. Tu peux le relire et me dire si ça va ? Merci !",
'commune taxe': "Administration communale de Herstal. Vous recevrez sous peu l'avertissement-extrait de rôle de la taxe déchets. Il est aussi disponible dans votre eBox, sur myebox.be.",
'syndicat': "La FGTB vous rappelle que la prime syndicale est à demander avant fin mars auprès de votre délégué.",
'assurance': "De : Ethias <noreply@ethias.be>\nVotre avis d'échéance est disponible dans votre espace client. Montant : 412,30 €, à payer pour le 15 janvier.",
'telecom': "De : Orange <info@orange.be>\nVotre facture de décembre est disponible : 38,00 €. Elle sera domiciliée le 12 janvier. https://www.orange.be/fr/my-account",
'2FA': "123456 est votre code de confirmation Facebook",
'SNCB retard': "SNCB : le train IC 1534 de 7 h 12 est supprimé. Prenez le suivant à 7 h 42. Infos sur belgiantrain.be",
'sport': "Le cours de yoga de jeudi est annulé. Votre carte 10 séances est prolongée d'une semaine.",
'famille': "Coucou maman, je suis bien arrivée à Bruxelles. Je t'appelle ce soir. Bisous",
'famille argent': "Papa, tu peux me verser les 40 € pour l'excursion ? Merci !",
'voisin': "Bonjour, un colis pour vous a été déposé chez moi au 14. Passez quand vous voulez. Nathalie",
'vente': "Bonjour, votre vélo est toujours disponible ? Je peux venir le voir samedi et payer en liquide.",
'newsletter tech': "De : Numerama <newsletter@numerama.com>\nWhatsApp, Netflix, Apple : les 5 actus de la semaine. Un faux SMS bpost circule, voici comment le reconnaître. https://www.numerama.com/tech/",
'mise en garde': "De : Belfius <info@belfius.be>\nAttention aux faux messages. Belfius ne vous enverra jamais de coursier pour récupérer votre carte et ne vous demandera jamais de transférer votre argent vers un compte sécurisé.",
'RH': "Bonjour à tous, les fiches de paie de décembre sont disponibles dans le portail habituel. Bonnes fêtes, Isabelle (RH)",
'fournisseur': "Bonjour, le devis 2026-044 est en pièce jointe (devis-2026-044.pdf). Il est valable 30 jours. N'hésitez pas si vous avez des questions.",
'nl honnête': "Beste, uw afspraak bij de tandarts is bevestigd op 5 januari om 10 uur. Tot dan!",
'en honnête': "Hi Marc, thanks for the call yesterday. I'll send the slides tomorrow. Best, Tom",
'Microsoft connexion': "De : Équipe des comptes Microsoft <account-security-noreply@accountprotection.microsoft.com>\nNouvelle connexion à votre compte Microsoft depuis la Belgique. Si c'est vous, ignorez ce message.",
'don': "Médecins Sans Frontières vous remercie pour votre don de 40 €. Votre attestation fiscale arrivera en février.",
};
var bilan = { S: [0, 0, 0, 0, 0], H: [0, 0, 0, 0, 0] };
function passe(jeu, nom, titre) {
  if (process.env.TOUT) console.log(titre);
  Object.keys(jeu).forEach(function (k) {
    var r = A(jeu[k]), v = r.niveau < 2 ? (r.question ? 1 : 0) : r.niveau;
    bilan[nom][v]++;
    if (process.env.TOUT || (nom === 'H' ? v > 1 : v < 2)) console.log('  ' + ['rien     ', 'question ', 'à vérifier', 'arnaque  '][v] + '  ' + k + '  [' + r.signes.map(function (s) { return s.id + s.p; }).join(' ') + ']');
  });
}
passe(S, 'S', 'ARNAQUES'); console.log('  ---'); passe(H, 'H', 'HONNÊTES');
console.log('30 arnaques : ' + bilan.S[3] + ' « arnaque », ' + bilan.S[2] + ' « à vérifier », ' + bilan.S[1] + ' question posée, ' + bilan.S[0] + ' rien');
console.log('30 honnêtes : ' + bilan.H[3] + ' « arnaque », ' + bilan.H[2] + ' « à vérifier », ' + bilan.H[1] + ' question posée, ' + bilan.H[0] + ' rien');
