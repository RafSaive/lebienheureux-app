import 'package:audio_service/audio_service.dart';

import '../config.dart';
import '../models/article.dart';
import 'ecoute_controller.dart';

/// Écran verrouillé, centre de contrôle, casque et voiture : montre l'article
/// en cours et transmet les boutons à l'[EcouteController].
class EcranVerrouille extends BaseAudioHandler implements VitrineEcoute {
  EcouteController? controleur;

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
  }) {
    if (article == null) {
      playbackState.add(
        PlaybackState(processingState: AudioProcessingState.idle),
      );
      mediaItem.add(null);
      return;
    }
    final image = Uri.tryParse(article.thumbUrl ?? article.imageUrl ?? '');
    mediaItem.add(
      MediaItem(
        id: '${article.id}',
        title: article.title,
        artist: AppConfig.appName,
        album: total > 1 ? 'Article ${rang + 1} sur $total' : 'Le journal',
        artUri: (image?.hasScheme ?? false) ? image : null,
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
        androidCompactActionIndices: const [0, 1, 2],
        processingState: prepare
            ? AudioProcessingState.buffering
            : AudioProcessingState.ready,
        playing: enLecture || prepare,
        speed: controleur?.vitesse ?? 1,
      ),
    );
  }

  @override
  Future<void> play() async => controleur?.reprendre();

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
