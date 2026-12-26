import 'package:audio_service/audio_service.dart';

import '../config.dart';
import '../models/article.dart';
import '../state/edition_controller.dart';
import '../util/dates.dart';
import 'ecoute_controller.dart';

/// Écran verrouillé, centre de contrôle, casque et voiture : montre l'article
/// en cours et transmet les boutons à l'[EcouteController].
///
/// Dans Android Auto, l'app a aussi son écran : l'édition du jour d'abord, puis
/// les derniers articles. La voiture peut la demander alors que l'app est
/// fermée.
class EcranVerrouille extends BaseAudioHandler implements VitrineEcoute {
  EcouteController? controleur;
  EditionController? edition;

  /// Les derniers articles du journal, pour qui veut choisir.
  Future<List<Article>> Function()? recents;

  static const _edition = 'edition';
  static const articles = 'articles';
  static const _article = 'article/';

  /// Assez pour choisir, pas assez pour quitter la route des yeux.
  static const _auChoix = 12;

  static Future<EcranVerrouille> creer() => AudioService.init(
    builder: EcranVerrouille.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'be.lebienheureux.lebienheureux.ecoute',
      androidNotificationChannelName: 'Écouter l’édition',
      androidNotificationIcon: 'drawable/ic_notification',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    ),
  );

  @override
  void montrer({
    required Article? article,
    required bool enLecture,
    required bool prepare,
    required int rang,
    required int total,
    DateTime? edition,
  }) {
    if (article == null) {
      playbackState.add(
        PlaybackState(
          processingState: AudioProcessingState.idle,
          systemActions: _voiture,
        ),
      );
      mediaItem.add(null);
      return;
    }
    mediaItem.add(
      _fiche(
        article,
        '$_article${article.id}',
        album: switch (edition) {
          final jour? =>
            'Sujet ${rang + 1} sur $total, édition du ${jourMois(jour)}',
          _ when total > 1 => 'Article ${rang + 1} sur $total',
          _ => 'Le journal',
        },
      ),
    );
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          enLecture ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: _voiture,
        androidCompactActionIndices: const [0, 1, 2],
        processingState: prepare
            ? AudioProcessingState.buffering
            : AudioProcessingState.ready,
        playing: enLecture || prepare,
        speed: controleur?.vitesse ?? 1,
      ),
    );
  }

  /// Ce que la voiture a le droit de demander : une ligne touchée, ou une
  /// phrase dite à voix haute.
  static const _voiture = {
    MediaAction.playFromMediaId,
    MediaAction.playFromSearch,
  };

  static MediaItem _fiche(Article a, String id, {required String album}) {
    final image = Uri.tryParse(a.thumbUrl ?? a.imageUrl ?? '');
    return MediaItem(
      id: id,
      title: a.title,
      artist: AppConfig.appName,
      album: album,
      artUri: (image?.hasScheme ?? false) ? image : null,
    );
  }

  Future<List<Article>> _choix() async =>
      (await recents?.call() ?? const []).take(_auChoix).toList();

  @override
  Future<List<MediaItem>> getChildren(
    String parentMediaId, [
    Map<String, dynamic>? options,
  ]) async {
    switch (parentMediaId) {
      case AudioService.recentRootId:
        return [?mediaItem.value];
      case articles:
        return [
          for (final a in await _choix())
            _fiche(a, '$_article${a.id}', album: 'Le journal'),
        ];
      default:
        final e = edition;
        if (e != null && e.edition == null) await e.charger();
        return [
          if (e?.edition case final lue?)
            _fiche(
              e!.articles.first,
              _edition,
              album: '${e.minutes} minutes, lues par Estelle',
            ).copyWith(title: 'L’édition du ${jourMois(lue.jour)}'),
          const MediaItem(
            id: articles,
            title: 'Les derniers articles',
            playable: false,
          ),
        ];
    }
  }

  @override
  Future<void> playFromMediaId(
    String mediaId, [
    Map<String, dynamic>? extras,
  ]) async {
    if (!mediaId.startsWith(_article)) return _lireEdition();
    final id = int.tryParse(mediaId.substring(_article.length));
    final choix = await _choix();
    final i = choix.indexWhere((a) => a.id == id);
    if (i < 0) return _lireEdition();
    // En voiture, personne n'est là pour répondre à une question : la voix du
    // téléphone prend le relais si Estelle n'a pas encore lu l'article.
    await controleur?.ecouter(choix, depuis: i, telephone: true);
  }

  /// « OK Google, lance l'édition du Bien Heureux » : quelle que soit la
  /// phrase, c'est l'édition qu'on veut.
  @override
  Future<void> playFromSearch(String query, [Map<String, dynamic>? extras]) =>
      _lireEdition();

  /// Sans édition prête, les derniers articles s'enchaînent.
  Future<void> _lireEdition() async {
    if (await edition?.ecouter() ?? false) return;
    await controleur?.ecouter(await _choix(), telephone: true);
  }

  /// Le bouton lecture de la voiture ou du casque, alors que rien ne joue.
  @override
  Future<void> play() async {
    if (controleur?.active ?? false) return controleur?.reprendre();
    return _lireEdition();
  }

  @override
  Future<void> pause() async => controleur?.pause();

  @override
  Future<void> skipToNext() async => controleur?.suivant();

  @override
  Future<void> skipToPrevious() async => controleur?.precedent();

  @override
  Future<void> stop() async {
    await controleur?.arreter();
    await super.stop();
  }
}
