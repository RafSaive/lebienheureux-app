import '../state/horloge.dart';
import '../state/pause_controller.dart';

/// Les petites phrases du capybara. Aucune ne demande quoi que ce soit : ni
/// série à tenir, ni jour manqué à rattraper.
abstract final class Attentions {
  /// La fin de la pause : (titre, phrase).
  static (String, String) fin(PauseController pause, Horloge horloge) {
    if (horloge.capybaraDort) {
      return (
        pause.toutLu || pause.finie ? 'Vous avez tout lu.' : 'Il est tard.',
        'Le capybara dort déjà, faites pareil.',
      );
    }
    if (pause.toutLu) {
      return ('Vous avez tout lu.', 'Le prochain journal arrive bientôt.');
    }
    return switch (horloge.moment) {
      Moment.nuit => (
        'Et puis c’est fini.',
        'Le capybara va dormir, faites pareil.',
      ),
      Moment.midi => ('Et puis c’est fini.', 'Bon appétit !'),
      _ => ('Et puis c’est fini.', 'Bonne fin de pause !'),
    };
  }

  static const _confidences = [
    'Bienheureux, mais pas saint.',
    'Il relit la page des sports. Il n’y en a pas.',
    'Un capybara ne court jamais après l’info. Il l’attend dans l’eau tiède.',
    'Il a lu les conditions générales jusqu’au bout. Il ne s’en remet pas.',
    'Son mot de passe est très long. Il ne vous le dira pas, et il a raison.',
    'Il n’a pas de compte. Vous non plus. On est bien.',
    'Il a proposé une rubrique Foin. La rédaction réfléchit.',
    'Il dit que le Wi-Fi passe mieux au bord de l’étang.',
  ];

  /// Ce qu'il répond quand on le touche. Certains jours sont particuliers.
  static String confidence(DateTime jour, int fois) {
    final special = switch ((jour.month, jour.day)) {
      (8, 26) => 'C’est l’anniversaire du journal. Il a mangé tout le gâteau.',
      (12, 24) => 'Il attend le père Noël. Il a laissé une carotte.',
      (12, 25) => 'Joyeux Noël. Il a reçu un chargeur, encore.',
      (12, 31) => 'Il a vérifié ses sauvegardes. C’est sa résolution.',
      (1, 1) => 'Bonne année ! Il a déjà changé tous ses mots de passe.',
      (4, 1) => 'Aujourd’hui, il ne croit rien de ce qu’il lit. Bonne idée.',
      (7, 21) => 'Bonne fête nationale. Il a pris le tram, il est en retard.',
      _ => null,
    };
    if (special != null && fois == 0) return special;
    return _confidences[(jour.day + fois) % _confidences.length];
  }
}
