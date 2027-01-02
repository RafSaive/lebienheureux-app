import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

/// Ramène aux onglets, même depuis une page posée sur plusieurs autres.
class RetourAuJournal extends ChangeNotifier {
  /// L'onglet demandé ; null pour la couverture, là où s'ouvre l'app.
  String? cible;

  void aller(String? onglet) {
    cible = onglet;
    notifyListeners();
  }
}

void revenirALaUne(BuildContext context) => allerALOnglet(context, null);

void allerALOnglet(BuildContext context, String? onglet) {
  context.read<RetourAuJournal>().aller(onglet);
  Navigator.of(context).popUntil((route) => route.isFirst);
}
