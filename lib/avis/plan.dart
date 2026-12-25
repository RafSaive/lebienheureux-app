import '../models/appareils.dart';
import '../models/article.dart';
import '../models/echeance.dart';
import '../state/reglages.dart';

/// Une notification prévue par le téléphone lui-même.
class AvisPrevu {
  const AvisPrevu({
    required this.id,
    required this.quand,
    required this.titre,
    required this.texte,
    required this.lien,
  });

  final int id;
  final DateTime quand;
  final String titre;
  final String texte;

  /// Ce qu'on ouvre en la touchant (`lebienheureux://…`).
  final String lien;
}

/// La règle affichée dans l'app. Le code ci-dessous la fait respecter.
const regleAvis =
    'Une notification par jour au maximum, sauf faille urgente sur l’un de vos '
    'appareils. Aucune entre 22 h et 7 h.';

/// Ce que le lecteur lit quand son téléphone refuse les notifications.
const avisRefuses =
    'Votre téléphone bloque les notifications de cette app. Vous pouvez les '
    'autoriser dans ses réglages.';

/// Quand l'app elle-même n'a pas pu se préparer à notifier.
const avisEnPanne =
    'L’app n’a pas réussi à préparer les notifications. Réessayez dans un '
    'instant.';

/// Les quatre choix, expliqués avant de demander quoi que ce soit : le titre,
/// ce qui arrive, un exemple.
const explicationsAvis = {
  Avis.reveil: (
    'Le Réveil, à 7 h',
    'Le journal du matin est servi. S’il n’est plus ouvert pendant une '
        'semaine, le Réveil se tait tout seul.',
    '☀️ La une est prête. Elle tient dans une tasse.',
  ),
  Avis.echeances: (
    'Vos échéances',
    'Trois jours avant une date que vous avez choisie dans « À faire ».',
    '📌 À faire avant le 31 décembre : Copilot, se connecter pour garder ses '
        'conversations.',
  ),
  Avis.dossiers: (
    'Un dossier que vous suivez',
    'Quand un nouvel épisode paraît. L’app regarde quelques fois par jour, '
        'quand le téléphone le permet.',
    '📂 GTA VI : un nouvel épisode.',
  ),
  Avis.failles: (
    'Une faille sur l’un de vos appareils',
    'Seulement s’il y a un geste à faire, comme une mise à jour. Elle peut '
        'arriver quelques heures après l’article.',
    '⚠️ iPhone : à lire aujourd’hui.',
  ),
};

/// Jours de Réveil programmés d'avance. Si l'app n'est plus ouverte pendant
/// une semaine, le Réveil se tait tout seul.
const joursDeReveil = 7;

const _idReveil = 100;
const _idEcheance = 200;
const idDossier = 300;
const idFaille = 400;

const _reveils = [
  'Le journal du matin est servi. Le café, c’est vous qui voyez.',
  'La une est prête. Elle tient dans une tasse.',
  'Le capybara a relu les nouvelles de la nuit. À vous.',
  'Quelques minutes de lecture, puis une vraie fin.',
  'Le journal est là. Il peut attendre le deuxième café.',
  'Ce qui a bougé pendant que vous dormiez, sans les cris.',
  'La pause du matin est prête. Deux, cinq ou dix minutes.',
];

/// Programme les jours à venir : le Réveil à 7 h, les échéances à 9 h. Un
/// jour qui a les deux n'en reçoit qu'une seule, à 7 h.
List<AvisPrevu> planifier({
  required DateTime maintenant,
  required bool reveil,
  required bool echeances,
  required List<Echeance> aRappeler,
}) {
  final parJour = <DateTime, List<Echeance>>{};
  if (echeances) {
    for (final e in aRappeler) {
      final r = e.rappel(maintenant);
      if (r == null) continue;
      parJour.putIfAbsent(DateTime(r.year, r.month, r.day), () => []).add(e);
    }
  }

  final prevus = <AvisPrevu>[];
  if (reveil) {
    for (var i = 0; prevus.length < joursDeReveil; i++) {
      final jour = DateTime(
        maintenant.year,
        maintenant.month,
        maintenant.day + i,
      );
      final quand = DateTime(jour.year, jour.month, jour.day, 7);
      if (!quand.isAfter(maintenant)) continue;
      final rappels = parJour.remove(jour);
      prevus.add(
        AvisPrevu(
          id: _idReveil + prevus.length,
          quand: quand,
          titre: '☀️ Le Réveil du Bien Heureux',
          texte: rappels == null
              ? _reveils[jour.weekday - 1]
              : 'Le journal est servi. À faire aussi : ${_enumerer(rappels)}.',
          lien: rappels == null
              ? 'lebienheureux://pause'
              : 'lebienheureux://a-faire',
        ),
      );
    }
  }

  final jours = parJour.keys.toList()..sort();
  for (final (i, jour) in jours.indexed) {
    final rappels = parJour[jour]!;
    prevus.add(
      AvisPrevu(
        id: _idEcheance + i,
        quand: DateTime(jour.year, jour.month, jour.day, 9),
        titre: rappels.length == 1
            ? '📌 À faire ${rappels.single.enClair}'
            : '📌 ${rappels.length} choses à faire bientôt',
        texte: '${_enumerer(rappels)}.',
        lien: 'lebienheureux://a-faire',
      ),
    );
  }
  return prevus;
}

String _enumerer(List<Echeance> e) => [for (final x in e) x.titre].join(' ; ');

/// Ce que la vérification en arrière-plan décide de signaler tout de suite.
class AvisImmediat {
  const AvisImmediat({
    required this.id,
    required this.titre,
    required this.texte,
    required this.article,
    this.urgent = false,
  });

  final int id;
  final String titre;
  final String texte;
  final Article article;
  final bool urgent;
}

/// Choisit au plus une notification parmi les articles parus depuis la
/// dernière vérification. Entre 22 h et 7 h : rien, l'article attendra dans
/// la pause du matin.
AvisImmediat? choisirAvis({
  required DateTime maintenant,
  required List<Article> nouveaux,
  required Reglages reglages,
  required Map<int, String> dossiers,
  required bool dejaUnAujourdhui,
}) {
  if (maintenant.hour >= 22 || maintenant.hour < 7) return null;

  if (reglages.avis(Avis.failles)) {
    for (final a in nouveaux) {
      final ap = appareilsConcernes(a, reglages.appareils);
      if (ap.isEmpty || !estUrgent(a)) continue;
      return AvisImmediat(
        id: idFaille,
        titre: '⚠️ ${ap.map((x) => x.nom).join(', ')} : à lire aujourd’hui',
        texte: a.title,
        article: a,
        urgent: true,
      );
    }
  }
  if (reglages.avis(Avis.dossiers) && !dejaUnAujourdhui) {
    for (final a in nouveaux) {
      for (final id in a.categoryIds) {
        if (!reglages.dossiers.contains(id)) continue;
        return AvisImmediat(
          id: idDossier,
          titre: '📂 ${dossiers[id] ?? 'Dossier suivi'} : un nouvel épisode',
          texte: a.title,
          article: a,
        );
      }
    }
  }
  return null;
}
