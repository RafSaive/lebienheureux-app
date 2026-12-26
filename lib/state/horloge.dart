import 'dart:async';

import 'package:flutter/foundation.dart' show ChangeNotifier;

/// Les rendez-vous de la journée.
enum Moment {
  matin('édition du matin'),
  midi('édition de midi'),
  apresMidi('l’après-midi'),
  soir('édition du soir'),
  nuit('édition de nuit');

  const Moment(this.libelle);
  final String libelle;

  static Moment de(DateTime d) => switch (d.hour) {
    >= 5 && < 11 => matin,
    >= 11 && < 14 => midi,
    >= 14 && < 18 => apresMidi,
    >= 18 && < 21 => soir,
    _ => nuit,
  };
}

/// L'heure du journal : elle choisit l'édition affichée et fait jaunir le
/// papier au fil de la journée, comme sur le site.
class Horloge extends ChangeNotifier {
  Horloge({DateTime Function()? maintenant})
    : _maintenant = maintenant ?? DateTime.now {
    _precedent = _signature();
  }

  final DateTime Function() _maintenant;
  Timer? _timer;
  late (Moment, int) _precedent;

  DateTime get maintenant => _maintenant();
  Moment get moment => Moment.de(maintenant);

  /// La nuit du papier : de 21 h à 6 h.
  bool get faitNuit => maintenant.hour >= 21 || maintenant.hour < 6;

  /// De 23 h à 6 h, le capybara dort.
  bool get capybaraDort => maintenant.hour >= 23 || maintenant.hour < 6;

  /// 0 le matin à 7 h, 1 le soir à 20 h, par pas d'une heure.
  double get ageDuPapier => ((maintenant.hour - 7) / 13).clamp(0, 1).toDouble();

  /// À appeler quand l'app passe au premier plan.
  void demarrer() {
    verifier();
    _timer ??= Timer.periodic(const Duration(minutes: 1), (_) => verifier());
  }

  void arreter() {
    _timer?.cancel();
    _timer = null;
  }

  void verifier() {
    final s = _signature();
    if (s == _precedent) return;
    _precedent = s;
    notifyListeners();
  }

  (Moment, int) _signature() => (moment, maintenant.hour);

  @override
  void dispose() {
    arreter();
    super.dispose();
  }
}
