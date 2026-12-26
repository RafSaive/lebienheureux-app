import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'services/wp_api.dart';
import 'telephone.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _registerLicenses();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final (prefs, telephone, _) = await (
    SharedPreferences.getInstance(),
    Telephone.ouvrir(),
    initializeDateFormatting('fr_FR'),
  ).wait;
  runApp(LebienheureuxApp(api: WpApi(), prefs: prefs, telephone: telephone));
}

/// Les polices embarquées sont sous licence SIL OFL, la voix du journal sous
/// CC BY 4.0 : l'écran des licences les cite.
void _registerLicenses() {
  const fonts = {
    'archivonarrow': 'Archivo Narrow',
    'baskervville': 'Baskervville',
    'crimsontext': 'Crimson Text',
    'gelasio': 'Gelasio',
    'opensans': 'Open Sans',
  };
  LicenseRegistry.addLicense(() async* {
    for (final MapEntry(key: file, value: name) in fonts.entries) {
      final text = await rootBundle.loadString('assets/fonts/OFL-$file.txt');
      yield LicenseEntryWithLineBreaks([name], text);
    }
    yield const LicenseEntryWithLineBreaks(
      ['Qwen3-TTS'],
      'Julie, la voix du journal, est une voix de synthèse produite avec '
      'Qwen3-TTS.\n\n'
      '© Alibaba Cloud. Licence Apache 2.0 : '
      'https://www.apache.org/licenses/LICENSE-2.0',
    );
    yield const LicenseEntryWithLineBreaks(
      ['Kyutai Pocket TTS'],
      'Estelle, la première voix du journal, est une voix de synthèse produite '
      'avec Kyutai Pocket TTS.\n\n'
      '© Kyutai. Licence Creative Commons Attribution 4.0 International '
      '(CC BY 4.0) : https://creativecommons.org/licenses/by/4.0/deed.fr',
    );
  });
}
