/// La trousse de secours : quoi faire, dans l'ordre, quand on vient de se
/// faire avoir. Tout est dans l'app, pour s'ouvrir même sans internet.
///
/// Numéros et adresses vérifiés à la source par la rédaction le 24 décembre
/// 2026 (cardstop.be, safeonweb.be, consumerconnect.be). À revérifier chaque
/// trimestre, en même temps que [verifieLe].
library;

const verifieLe = '24 décembre 2026';

const cardStopNumero = '078170170';
const cardStopAffiche = '078 170 170';
const safeonwebAdresse = 'suspect@safeonweb.be';
const consumerConnect = 'https://consumerconnect.be/';
const ficheFrigo = 4737;

/// Ce qu'un bouton d'étape déclenche.
enum GesteSecours { cardStop, proche, safeonweb, consumerConnect }

class EtapeSecours {
  const EtapeSecours(this.titre, this.texte, {this.geste});

  final String titre;
  final String texte;
  final GesteSecours? geste;
}

class FicheSecours {
  const FicheSecours({
    required this.id,
    required this.question,
    required this.calme,
    required this.etapes,
  });

  final String id;

  /// La réponse du lecteur à « Que s'est-il passé ? ».
  final String question;

  /// Une phrase pour respirer avant d'agir.
  final String calme;
  final List<EtapeSecours> etapes;
}

const _parlerAUnProche = EtapeSecours(
  'Parlez-en à un proche',
  'Un escroc ou la honte vous pousseront souvent à garder l’arnaque secrète. '
      'Racontez tout : ces arnaques marchent aussi sur des gens très '
      'prudents !',
  geste: GesteSecours.proche,
);

const fichesSecours = [
  FicheSecours(
    id: 'code',
    question: 'J’ai donné un code ou le numéro de ma carte',
    calme: 'Vous pouvez encore arrêter les dégâts. Commencez par la carte.',
    etapes: [
      EtapeSecours(
        'Appelez Card Stop maintenant',
        'Le 078 170 170 bloque les cartes de toutes les banques belges. '
            'Dites que vous avez donné votre code ou votre numéro de carte. '
            'C’est aussi le numéro de Fraudstop, qui aide à fermer l’accès à '
            'votre banque en ligne.',
        geste: GesteSecours.cardStop,
      ),
      EtapeSecours(
        'Appelez votre banque',
        'Utilisez le numéro de son site officiel ou celui qui figure au dos '
            'de la carte. Demandez de vérifier les derniers paiements et de '
            'bloquer l’accès au compte.',
      ),
      EtapeSecours(
        'Ne répondez plus à la personne',
        'Ne rappelez pas son numéro, même si elle vous presse. Personne de '
            'sérieux ne vous demandera un second code pour « annuler » le '
            'premier.',
      ),
      EtapeSecours(
        'Changez le mot de passe concerné',
        'Si vous avez aussi donné un mot de passe, changez-le partout où '
            'vous l’utilisez, en commençant par votre boîte e-mail.',
      ),
      _parlerAUnProche,
    ],
  ),
  FicheSecours(
    id: 'appel',
    question: 'On m’appelle « de la banque »',
    calme: 'Vous avez le droit de raccrocher. Une vraie banque comprendra.',
    etapes: [
      EtapeSecours(
        'Raccrochez',
        'Même si le bon numéro s’affiche : un escroc peut afficher '
            'n’importe quel numéro. Vous n’avez pas besoin de vous justifier.',
      ),
      EtapeSecours(
        'Ne donnez aucun code',
        'Ni la banque ni un service public ne demandent par téléphone le '
            'code de la carte, celui d’itsme ou une signature avec le lecteur '
            'de carte.',
      ),
      EtapeSecours(
        'Rappelez vous-même la banque',
        'Prenez le numéro au dos de la carte ou sur son site officiel, pas '
            'celui que la personne vous a donné.',
      ),
      EtapeSecours(
        'Vous avez déjà donné un code ?',
        'Alors appelez Card Stop tout de suite.',
        geste: GesteSecours.cardStop,
      ),
      _parlerAUnProche,
    ],
  ),
  FicheSecours(
    id: 'clic',
    question: 'J’ai cliqué sur un lien douteux',
    calme:
        'Un clic seul est rarement grave. Ce qui compte, c’est ce que vous '
        'avez fait ensuite.',
    etapes: [
      EtapeSecours(
        'Fermez la page et ne remplissez rien',
        'N’installez rien non plus, même si la page annonce un virus.',
      ),
      EtapeSecours(
        'Vous avez tapé un mot de passe ?',
        'Changez-le depuis le vrai site, en tapant vous-même son adresse. '
            'Faites de même partout où vous utilisez le même.',
      ),
      EtapeSecours(
        'Vous avez donné votre carte ou un code ?',
        'Appelez Card Stop tout de suite.',
        geste: GesteSecours.cardStop,
      ),
      EtapeSecours(
        'Vous avez installé quelque chose ?',
        'Coupez le Wi-Fi et les données mobiles, désinstallez l’application, '
            'puis demandez de l’aide à un proche avant de rouvrir votre '
            'banque sur cet appareil.',
        geste: GesteSecours.proche,
      ),
      EtapeSecours(
        'Transférez le message, puis supprimez-le',
        'Safeonweb, le service du Centre pour la Cybersécurité Belgique, '
            's’en sert pour faire bloquer les faux sites.',
        geste: GesteSecours.safeonweb,
      ),
    ],
  ),
  FicheSecours(
    id: 'argent',
    question: 'Mon argent est déjà parti',
    calme:
        'Chaque minute compte pour la banque, pas pour vous culpabiliser. '
        'Dans l’ordre :',
    etapes: [
      EtapeSecours(
        'Appelez Card Stop',
        'Pour que rien d’autre ne parte.',
        geste: GesteSecours.cardStop,
      ),
      EtapeSecours(
        'Appelez votre banque',
        'Demandez de tenter de rappeler le virement et de contester les '
            'paiements. Notez l’heure de l’appel et le nom de la personne.',
      ),
      EtapeSecours(
        'Gardez les preuves',
        'Captures d’écran, numéros, messages, e-mails, extrait de compte. '
            'Ne supprimez rien avant la plainte.',
      ),
      EtapeSecours(
        'Déposez plainte à la police locale',
        'Au commissariat, avec vos preuves. La banque demandera souvent une '
            'copie de la plainte.',
      ),
      EtapeSecours(
        'Signalez l’arnaque',
        'ConsumerConnect, le guichet du SPF Économie, recueille les '
            'signalements. Il ne remplace pas la plainte et ne récupère pas '
            'l’argent.',
        geste: GesteSecours.consumerConnect,
      ),
      _parlerAUnProche,
    ],
  ),
];
