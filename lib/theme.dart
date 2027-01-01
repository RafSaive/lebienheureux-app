import 'package:flutter/material.dart';

/// Familles déclarées dans pubspec.yaml.
abstract final class Fonts {
  static const manchette = 'Baskervville';
  static const titre = 'CrimsonText';
  static const sans = 'OpenSans';
  static const texte = 'Gelasio';
  static const tampon = 'ArchivoNarrow';
}

/// Papier et encres du journal, relevés sur lebienheureux.be (thème
/// « lbnpapier »). Il en existe trois tirages : de jour (le papier jaunit au
/// fil des heures), de nuit, et de jour très contrasté pour le grand confort.
@immutable
class Encres extends ThemeExtension<Encres> {
  Encres({
    required this.papier,
    required this.papierCreux,
    required this.encre,
    required this.encrePale,
    required this.encreDoux,
    required this.titre,
    required this.filet,
    required this.filetMoyen,
    required this.rouge,
    required this.jaune,
    required this.plein,
    required this.surPlein,
    this.nuit = false,
  });

  /// Tirage de jour. [age] va de 0 (papier frais du matin) à 1 (journal
  /// du soir, un peu jauni).
  factory Encres.jour({double age = 0}) => Encres(
    papier: Color.lerp(
      const Color(0xFFFAF8F3),
      const Color(0xFFF6EFDF),
      age.clamp(0, 1),
    )!,
    papierCreux: Color.lerp(
      const Color(0xFFF0EDE5),
      const Color(0xFFECE3CE),
      age.clamp(0, 1),
    )!,
    encre: const Color(0xFF000000),
    encrePale: const Color(0xFF5F6675),
    encreDoux: const Color(0xFF1E2939),
    titre: const Color(0xFF101828),
    filet: const Color(0xFFD1D5DC),
    filetMoyen: const Color(0xFFA1A1A1),
    rouge: const Color(0xFFA70003),
    jaune: const Color(0xFFF1C400),
    plein: const Color(0xFF101828),
    surPlein: const Color(0xFFFAF8F3),
  );

  /// Tirage de jour du grand confort : papier clair, gris foncés.
  factory Encres.contraste() => Encres(
    papier: const Color(0xFFFFFEFA),
    papierCreux: const Color(0xFFF3EFE4),
    encre: const Color(0xFF000000),
    encrePale: const Color(0xFF3A404C),
    encreDoux: const Color(0xFF101828),
    titre: const Color(0xFF000000),
    filet: const Color(0xFF8A909C),
    filetMoyen: const Color(0xFF6A7282),
    rouge: const Color(0xFF970003),
    jaune: const Color(0xFFF1C400),
    plein: const Color(0xFF000000),
    surPlein: const Color(0xFFFFFFFF),
  );

  /// « L'édition de nuit » : brun foncé et encre claire.
  factory Encres.nuit({bool contraste = false}) => Encres(
    papier: contraste ? const Color(0xFF12100E) : const Color(0xFF1B1916),
    papierCreux: const Color(0xFF2A2722),
    encre: contraste ? const Color(0xFFFFFAEE) : const Color(0xFFEFE8DA),
    encrePale: contraste ? const Color(0xFFD5CCBB) : const Color(0xFFADA595),
    encreDoux: const Color(0xFFDDD4C3),
    titre: contraste ? const Color(0xFFFFFFFF) : const Color(0xFFF7F1E5),
    filet: contraste ? const Color(0xFF7A7365) : const Color(0xFF454037),
    filetMoyen: const Color(0xFF6E6759),
    rouge: const Color(0xFFF0A08F),
    jaune: const Color(0xFFF1C400),
    plein: const Color(0xFFEFE8DA),
    surPlein: const Color(0xFF1B1916),
    nuit: true,
  );

  final Color papier;
  final Color papierCreux;
  final Color encre;
  final Color encrePale;
  final Color encreDoux;
  final Color titre;
  final Color filet;
  final Color filetMoyen;

  /// Le rouge du journal ; une encre plus claire la nuit, pour rester lisible.
  final Color rouge;
  Color get pli => Color.lerp(
    papier,
    rouge,
    nuit
        ? .12
        : titre == Colors.black
        ? .095
        : .065,
  )!;
  final Color jaune;

  /// Fond des boutons pleins et couleur de leur texte.
  final Color plein;
  final Color surPlein;
  final bool nuit;

  late final Typo typo = Typo(this);

  @override
  Encres copyWith() => this;

  @override
  Encres lerp(Encres? other, double t) {
    if (other == null || identical(other, this)) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return Encres(
      papier: mix(papier, other.papier),
      papierCreux: mix(papierCreux, other.papierCreux),
      encre: mix(encre, other.encre),
      encrePale: mix(encrePale, other.encrePale),
      encreDoux: mix(encreDoux, other.encreDoux),
      titre: mix(titre, other.titre),
      filet: mix(filet, other.filet),
      filetMoyen: mix(filetMoyen, other.filetMoyen),
      rouge: mix(rouge, other.rouge),
      jaune: mix(jaune, other.jaune),
      plein: mix(plein, other.plein),
      surPlein: mix(surPlein, other.surPlein),
      nuit: t < 0.5 ? nuit : other.nuit,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Encres &&
      other.papier == papier &&
      other.encre == encre &&
      other.encrePale == encrePale &&
      other.rouge == rouge &&
      other.nuit == nuit;

  @override
  int get hashCode => Object.hash(papier, encre, encrePale, rouge, nuit);
}

/// Styles de texte du journal, repris des feuilles de style du site.
class Typo {
  Typo(Encres e)
    : signe = TextStyle(
        fontFamily: Fonts.sans,
        fontSize: 12,
        height: 16 / 12,
        color: e.rouge,
      ),
      titreUne = TextStyle(
        fontFamily: Fonts.titre,
        fontSize: 25,
        height: 1.2,
        fontWeight: FontWeight.w600,
        color: e.titre,
      ),
      titreCarte = TextStyle(
        fontFamily: Fonts.titre,
        fontSize: 20,
        height: 1.25,
        fontWeight: FontWeight.w600,
        color: e.titre,
      ),
      resume = TextStyle(
        fontFamily: Fonts.texte,
        fontSize: 15,
        height: 1.45,
        color: e.encre,
      ),
      credit = TextStyle(
        fontFamily: Fonts.sans,
        fontSize: 12,
        height: 16 / 12,
        letterSpacing: 0.24,
        color: e.encrePale,
      ),
      note = TextStyle(
        fontFamily: Fonts.sans,
        fontSize: 13.5,
        height: 1.45,
        color: e.encrePale,
      ),
      bouton = const TextStyle(
        fontFamily: Fonts.sans,
        fontSize: 15,
        height: 1.25,
        fontWeight: FontWeight.w600,
      ),
      etiquette = TextStyle(
        fontFamily: Fonts.sans,
        fontSize: 14.4,
        height: 20.57 / 14.4,
        letterSpacing: 0.36,
        color: e.encre,
      ),
      nav = TextStyle(
        fontFamily: Fonts.sans,
        fontSize: 13,
        letterSpacing: 1.3,
        color: e.encre,
      ),
      corps = TextStyle(
        fontFamily: Fonts.texte,
        fontSize: 18,
        height: 28 / 18,
        color: e.encre,
      ),
      titreArticle = TextStyle(
        fontFamily: Fonts.titre,
        fontSize: 31,
        height: 34 / 30,
        color: e.encre,
      ),
      titrePage = TextStyle(
        fontFamily: Fonts.titre,
        fontSize: 28,
        height: 1.15,
        fontWeight: FontWeight.w600,
        color: e.titre,
      ),
      chapo = TextStyle(
        fontFamily: Fonts.titre,
        fontStyle: FontStyle.italic,
        fontSize: 21,
        height: 1.5,
        color: e.encreDoux,
      );

  /// « 🛰️ ACTUALITÉS • 25 OCTOBRE 2026 »
  TextStyle get rubrique => signe.copyWith(
    fontFamily: Fonts.tampon,
    fontSize: 13.5,
    letterSpacing: 1,
    fontWeight: FontWeight.bold,
  );
  final TextStyle signe;
  final TextStyle titreUne;
  final TextStyle titreCarte;
  final TextStyle resume;
  final TextStyle credit;

  /// Explications en petit : règles, limites, mode d'emploi.
  final TextStyle note;
  final TextStyle bouton;

  /// En-têtes de bloc : « BIEN EXPLIQUÉ ……… TOUT VOIR › »
  final TextStyle etiquette;
  final TextStyle nav;

  /// Corps des articles : Georgia 18/28 sur le site, Gelasio ici.
  final TextStyle corps;
  final TextStyle titreArticle;

  /// Titre d'un écran de l'app : « À faire avant le… », « Que s'est-il passé ? ».
  final TextStyle titrePage;
  final TextStyle chapo;
}

/// Agrandit une échelle de texte sans perdre celle du téléphone, qui n'est pas
/// toujours proportionnelle (Android 14 et suivants).
class EchelleMultipliee extends TextScaler {
  const EchelleMultipliee(this.base, this.facteur);

  final TextScaler base;
  final double facteur;

  @override
  double scale(double fontSize) => base.scale(fontSize) * facteur;

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => base.textScaleFactor * facteur;

  @override
  bool operator ==(Object other) =>
      other is EchelleMultipliee &&
      other.base == base &&
      other.facteur == facteur;

  @override
  int get hashCode => Object.hash(base, facteur);
}

extension JournalTheme on BuildContext {
  Encres get encres => Theme.of(this).extension<Encres>()!;
  Typo get typo => encres.typo;
}

ThemeData buildTheme(Encres e, {bool grandConfort = false}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFFA70003),
    brightness: e.nuit ? Brightness.dark : Brightness.light,
    primary: e.rouge,
    surface: e.papier,
    onSurface: e.encre,
  );
  // Une cible tactile confortable : 48 points pour tous, 60 en grand confort.
  final hauteur = grandConfort ? 60.0 : 48.0;
  final forme = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: e.papier,
    canvasColor: e.papier,
    fontFamily: Fonts.sans,
    extensions: [e],
    appBarTheme: AppBarTheme(
      backgroundColor: e.papier,
      foregroundColor: e.encre,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
    ),
    iconTheme: IconThemeData(color: e.encre),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: e.encre),
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: e.papier,
      shape: const RoundedRectangleBorder(),
    ),
    dividerTheme: DividerThemeData(color: e.filet, thickness: 1, space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: e.rouge),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: e.rouge,
      selectionColor: e.jaune.withValues(alpha: e.nuit ? 0.3 : 0.45),
      selectionHandleColor: e.rouge,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: e.papier,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: e.papier,
      surfaceTintColor: Colors.transparent,
      shape: forme,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: e.plein,
      contentTextStyle: TextStyle(
        fontFamily: Fonts.sans,
        fontSize: 14,
        color: e.surPlein,
      ),
      behavior: SnackBarBehavior.floating,
    ),
    // Boutons des écrans de l'app. Ceux des articles gardent le cadre rouge
    // du site (voir journalButtonStyle).
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: e.plein,
        foregroundColor: e.surPlein,
        minimumSize: Size(64, hauteur),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        shape: forme,
        textStyle: e.typo.bouton,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: e.titre,
        side: BorderSide(color: e.titre),
        minimumSize: Size(64, hauteur),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        shape: forme,
        textStyle: e.typo.bouton,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: e.rouge,
        minimumSize: Size(48, hauteur),
        textStyle: e.typo.bouton,
      ),
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? e.rouge : e.papierCreux,
      ),
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? e.papier : e.encrePale,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? e.rouge : e.filetMoyen,
      ),
    ),
  );
}

Duration tempsDuPli(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : const Duration(milliseconds: 180);

AnimationStyle animationJournal(BuildContext context) => AnimationStyle(
  duration: tempsDuPli(context),
  reverseDuration: tempsDuPli(context),
);
