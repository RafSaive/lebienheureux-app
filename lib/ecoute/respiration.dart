/// Fait respirer les longues phrases, comme un présentateur à l'antenne.
///
/// Une phrase trop longue est coupée en deux à « , et » ou « , mais », et une
/// virgule s'ajoute là où l'on reprend son souffle. Rien ne change à l'écran :
/// seule la voix reçoit ce texte.
///
/// Estelle suit la même règle (`tool/respiration.py`), avec les mêmes exemples
/// (`test/respiration.json`).
abstract final class Respiration {
  /// Au-delà, une phrase peut être coupée en deux.
  static const _phraseLongue = 22;

  /// Nombre de mots dits d'affilée, sans pause.
  static const _souffle = 12;

  static final _mot = _re(r"[\p{L}\p{N}_’'-]+");
  static final _finDePhrase = _re(r'(?<=[.!?…]) (?=[A-ZÀ-ÖØ-Þ«\p{Nd}])');
  static final _coupure = _re(r', (et|mais|puis|or|donc) (?=[\p{L}\p{N}])');
  static final _sansPause = _re(r'[^,;:.!?…()«»]+');

  /// Là où l'on reprend son souffle le plus naturellement.
  static final _fort = _re(
    r' (?=(?:'
    r'avant (?:de |d[’'
    "'"
    r']|qu)|après (?:avoir|être|qu|le |la |les |un |une )|'
    r'parce qu|alors qu|tandis qu|lorsqu|puisqu|ainsi qu|plutôt qu|afin d|'
    r'pendant |depuis |malgré (?!tout)|selon (?!le(?:quel|squel)|laquelle)|'
    "jusqu[’']?(?:au|en) |jusqu[’']aux |jusqu[’']à ce qu|"
    r'au lieu d|grâce (?:à|au)|'
    r'à partir d|quand (?!même)|dont |qui |'
    r'(?:sans|pour) (?!votre|notre|autre|quatre)[\p{L}\p{N}_]+(?:er|ir|re) |'
    r'en (?!avant)[\p{L}\p{N}_]+ant ))',
  );

  /// « la commande indiquée dans l’article » se dit d'une traite.
  static final _faible = _re(" (?=dans (?!l[’']article))");

  /// Un groupe glissé entre le sujet et son verbe se referme avant le verbe.
  static final _verbe = _re(
    r' (?=(?:a|ont|est|sont|avait|avaient|était|étaient|sera|seront|fait|font|'
    r'peut|peuvent|pourrait|pourraient|doit|doivent|devrait|devraient|va|vont)'
    r' [\p{L}\p{N}_])',
  );

  static final _subordonnee = _re(
    "(?<![\\p{L}\\p{N}_])(?:qu[ei’']|dont|où|si|quand|lorsqu)",
  );

  /// Des mots qu'on ne sépare pas de ce qui les suit.
  static final _lies =
      ('le la les l un une des du de d à au aux en et ou ni ce cet cette ces '
              'celui celle ceux celles là cas moment jour plus moins pas très '
              'si aussi bien même juste peu tout tous toutes que qu qui ne n '
              's se il elle ils elles on y dès non est sont était '
              'sur sous avec pour sans chez par vers entre dans comme mais car '
              'or donc deux trois quatre cinq dont où me te lui leur nous vous '
              // Des verbes qui appellent « dans » : « entrer dans ».
              'entrent entrer entré entrés tient tiennent tenir arrive '
              'arrivent arriver arrivé met mettent mettre mis mise passe '
              'passent passer passé tombe tombent tomber tombé reste restent '
              'rester resté vit vivent vivre enferme enferment range rangent '
              'ranger rangé glisse glissent intègre intègrent intégré installe '
              'installé installée cache cachent caché figure figurent')
          .split(' ')
          .toSet();

  static RegExp _re(String motif) => RegExp(motif, unicode: true);

  /// Le même texte, avec les pauses d'un présentateur.
  static String respirer(String texte) =>
      texte.split(_finDePhrase).map(_phrase).join(' ');

  static String _phrase(String phrase) {
    if (_nombre(phrase) > _phraseLongue) {
      if (_plusCentral(_coupure, phrase, 8, 8) case final c?) {
        final liaison = c.trouve.group(1)!;
        return '${_phrase('${c.avant}.')} '
            '${_phrase('${liaison[0].toUpperCase()}${liaison.substring(1)} '
            '${c.apres}')}';
      }
    }
    return phrase.replaceAllMapped(_sansPause, (m) => _souffler(m.group(0)!));
  }

  static String _souffler(String texte) {
    if (_nombre(texte) <= _souffle) return texte;
    if (_plusCentral(_fort, texte, 5, 3) case final c?) {
      return '${_souffler(c.avant)}, ${_souffler(c.apres)}';
    }
    final c = _plusCentral(_faible, texte, 5, 5);
    if (c == null) return texte;
    if (!_aSonVerbe(c.avant)) {
      // « que votre NAS est concerné » : ce sujet-là reste avec son verbe.
      if (_plusCentral(_verbe, c.apres, 4, 2) case final v?
          when !_subordonnee.hasMatch(v.avant)) {
        return '${c.avant}, ${v.avant}, ${_souffler(v.apres)}';
      }
    }
    return '${_souffler(c.avant)}, ${_souffler(c.apres)}';
  }

  /// Le verbe principal est déjà passé ; « qui a », « dont est » ne comptent
  /// pas.
  static bool _aSonVerbe(String texte) => _verbe
      .allMatches(texte)
      .any(
        (m) => !const {
          'qui',
          'dont',
          'où',
        }.contains(_dernier(texte.substring(0, m.start))),
      );

  /// L'endroit qui partage le mieux [texte] en deux.
  static ({String avant, String apres, RegExpMatch trouve})? _plusCentral(
    RegExp motif,
    String texte,
    int miniAvant,
    int miniApres,
  ) {
    ({String avant, String apres, RegExpMatch trouve})? choix;
    int? ecart;
    for (final m in motif.allMatches(texte)) {
      final avant = texte.substring(0, m.start);
      final apres = texte.substring(m.end);
      final a = _nombre(avant);
      final b = _nombre(apres);
      if (a < miniAvant || b < miniApres) continue;
      if (_lies.contains(_dernier(avant))) continue;
      final e = (a - b).abs();
      if (ecart == null || e < ecart) {
        ecart = e;
        choix = (avant: avant, apres: apres, trouve: m);
      }
    }
    return choix;
  }

  static int _nombre(String texte) => _mot.allMatches(texte).length;

  /// Le dernier mot, sans ce qui s'y élide : « qu'ils » donne « ils ».
  static String _dernier(String texte) =>
      _mot
          .allMatches(texte)
          .lastOrNull
          ?.group(0)!
          .toLowerCase()
          .split(RegExp("[’']"))
          .last ??
      '';
}
