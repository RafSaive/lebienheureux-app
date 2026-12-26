import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

import 'edition_lue.dart';

/// Le lecteur audio, réduit à ce dont l'écoute a besoin (et remplaçable dans
/// les tests).
abstract class Lecteur {
  Future<void> preparer();

  /// Remplace la file par ce premier morceau : un fichier du téléphone, une
  /// adresse https, un extrait (`https://…#t=début,fin`) ou un son de l'app
  /// (`assets/…`).
  Future<void> charger(String chemin);

  /// Ajoute un morceau à la suite, sans blanc entre les deux.
  Future<void> ajouter(String chemin);

  Future<void> allerA(int index);
  Future<void> jouer();
  Future<void> pause();
  Future<void> arreter();
  Future<void> vitesse(double v);

  /// Rang du morceau en cours.
  Stream<int> get morceau;

  /// La file est épuisée.
  Stream<void> get epuise;

  /// Un morceau ne se joue pas (réseau perdu, fichier abîmé).
  Stream<void> get panne;

  /// Le téléphone a coupé ou rendu le son (appel, casque débranché…).
  Stream<bool> get enLecture;

  Future<void> dispose();
}

class LecteurJustAudio implements Lecteur {
  final _player = AudioPlayer();

  @override
  Future<void> preparer() async {
    final session = await AudioSession.instance;
    // « Parole » : un appel met en pause au lieu de baisser le son.
    await session.configure(const AudioSessionConfiguration.speech());
  }

  @override
  Future<void> charger(String chemin) async {
    await _player.setAudioSources([_source(chemin)]);
  }

  @override
  Future<void> ajouter(String chemin) =>
      _player.addAudioSource(_source(chemin));

  static AudioSource _source(String chemin) {
    if (EditionLue.lireExtrait(chemin) case final e?) {
      return ClippingAudioSource(
        child: AudioSource.uri(Uri.parse(e.url)),
        start: e.debut,
        end: e.fin,
      );
    }
    return _entier(chemin);
  }

  static AudioSource _entier(String chemin) => switch (chemin) {
    _ when chemin.startsWith('https://') => AudioSource.uri(Uri.parse(chemin)),
    _ when chemin.startsWith('assets/') => AudioSource.asset(chemin),
    _ => AudioSource.file(chemin),
  };

  @override
  Future<void> allerA(int index) => _player.seek(Duration.zero, index: index);

  @override
  Future<void> jouer() async {
    // `play` ne rend la main qu'à la fin de la lecture : on ne l'attend pas.
    // ignore: unawaited_futures
    _player.play();
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> arreter() => _player.stop();

  @override
  Future<void> vitesse(double v) => _player.setSpeed(v);

  @override
  Stream<int> get morceau =>
      _player.currentIndexStream.where((i) => i != null).cast<int>();

  @override
  Stream<void> get epuise => _player.processingStateStream.where(
    (s) => s == ProcessingState.completed,
  );

  @override
  Stream<void> get panne => _player.errorStream;

  @override
  Stream<bool> get enLecture => _player.playingStream;

  @override
  Future<void> dispose() => _player.dispose();
}
