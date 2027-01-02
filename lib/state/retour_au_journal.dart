import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

/// Ramène à la couverture, l'écran où s'ouvre l'app, même depuis une page
/// posée sur plusieurs autres.
class RetourAuJournal extends ChangeNotifier {
  void refermer() => notifyListeners();
}

void revenirALaUne(BuildContext context) {
  context.read<RetourAuJournal>().refermer();
  Navigator.of(context).popUntil((route) => route.isFirst);
}
