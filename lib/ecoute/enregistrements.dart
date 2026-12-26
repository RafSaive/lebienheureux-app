import '../models/article.dart';
import '../services/wp_api.dart';
import '../util/edits.dart';

/// Les voix de synthèse qui ont lu le journal, avec le crédit que demande leur
/// licence. La description du média dit laquelle a parlé.
enum VoixDuJournal {
  estelle('Estelle', 'de Kyutai (Pocket TTS, CC BY 4.0)'),
  julie('Julie', 'd’Alibaba (Qwen3-TTS, Apache 2.0)');

  const VoixDuJournal(this.nom, this.credit);

  final String nom;

  /// La suite de « une voix de synthèse… ».
  final String credit;

  static VoixDuJournal lire(String description) =>
      description.contains('Qwen3') ? julie : estelle;
}

/// Un article déjà lu par la voix du journal : la rédaction dépose le fichier
/// audio dans les médias du site, rattaché à l'article.
class Enregistrement {
  const Enregistrement({
    required this.articleId,
    required this.url,
    this.duree,
    this.edits = 0,
    this.voix = VoixDuJournal.estelle,
  });

  final int articleId;
  final String url;
  final Duration? duree;

  /// Nombre d'EDIT que comptait l'article quand il a été lu.
  final int edits;
  final VoixDuJournal voix;

  /// Un EDIT paru depuis : l'enregistrement ne dit plus la même chose que
  /// l'article, il vaut mieux lire le texte à jour.
  bool aJour(Article a) => lireEdits(a.contentHtml).length <= edits;

  /// La description du média porte la version lue :
  /// « Texte lu : version du 2026-12-24T17:15:55, 0 EDIT. Voix de synthèse :
  /// Julie, Qwen3-TTS (Apache 2.0). »
  static final _version = RegExp(r'version du [^,]+, (\d+) EDIT');

  static Enregistrement? fromWp(Map<String, dynamic> json) {
    final article = json['post'];
    final url = json['source_url'];
    if (article is! int || url is! String || !url.startsWith('https://')) {
      return null;
    }
    final description = json['description'];
    final texte = description is Map ? '${description['rendered']}' : '';
    final version = _version.firstMatch(texte);
    // Un autre fichier audio (un extrait dans un article) n'est pas une lecture.
    if (version == null) return null;
    final details = json['media_details'];
    final secondes = details is Map ? details['length'] : null;
    return Enregistrement(
      articleId: article,
      url: url,
      duree: secondes is num ? Duration(seconds: secondes.round()) : null,
      edits: int.parse(version.group(1)!),
      voix: VoixDuJournal.lire(texte),
    );
  }
}

/// Retrouve les enregistrements du site. Une demande pour toute une pause.
class Enregistrements {
  Enregistrements(this._api, {DateTime Function()? maintenant})
    : _maintenant = maintenant ?? DateTime.now;

  /// Une lecture peut être refaite, pour un mot mal dit : on redemande au site
  /// de temps en temps, sans attendre que l'app redémarre.
  static const _fraicheur = Duration(minutes: 10);

  final WpApi _api;
  final DateTime Function() _maintenant;
  final _connus = <int, Enregistrement>{};
  final _demandes = <int, DateTime>{};

  /// Le site n'a pas répondu à la dernière demande : un enregistrement manque
  /// peut-être seulement au téléphone.
  bool get injoignable => _injoignable;
  bool _injoignable = false;

  Future<Map<int, Enregistrement>> pour(List<Article> articles) async {
    final maintenant = _maintenant();
    bool recent(int id) =>
        maintenant.difference(_demandes[id] ?? DateTime(0)) < _fraicheur;
    final manquants = [
      for (final a in articles)
        // Une lecture dépassée par un EDIT a peut-être été refaite depuis.
        if (!(_connus[a.id]?.aJour(a) ?? false) || !recent(a.id)) a.id,
    ];
    _injoignable = false;
    if (manquants.isNotEmpty) {
      try {
        // Du plus ancien au plus récent : le dernier déposé l'emporte.
        for (final e in (await _api.fetchEnregistrements(manquants)).reversed) {
          _connus[e.articleId] = e;
        }
        for (final id in manquants) {
          _demandes[id] = maintenant;
        }
      } on ApiException {
        _injoignable = true;
      }
    }
    return {
      for (final a in articles)
        if (_connus[a.id] case final e? when e.aJour(a)) a.id: e,
    };
  }
}
