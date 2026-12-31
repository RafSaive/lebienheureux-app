import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

/// Le lecteur audio, réduit à ce dont l'écoute a besoin (et remplaçable dans
/// les tests).
abstract class Lecteur {
  Future<void> preparer();

  /// Remplace la file par ce premier morceau : un fichier du téléphone, une
  /// adresse https ou un son de l'app (`assets/…`).
  Future<void> charger(String chemin);

  /// Ajoute un morceau à la suite, sans blanc entre les deux.
  Future<void> ajouter(String chemin);

  Future<void> allerA(int index, [Duration position = Duration.zero]);
  Future<void> jouer();
  Future<void> pause();
  Future<void> arreter();
  Future<void> vitesse(double v);

  /// Où l'on en est dans le morceau en cours.
  Duration get position;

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

  static AudioSource _source(String chemin) => switch (chemin) {
    _ when chemin.startsWith('https://') => AudioSource.uri(Uri.parse(chemin)),
    _ when chemin.startsWith('assets/') => AudioSource.asset(chemin),
    _ => AudioSource.file(chemin),
  };

  @override
  Future<void> allerA(int index, [Duration position = Duration.zero]) =>
      _player.seek(position, index: index);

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
  Duration get position => _player.position;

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
