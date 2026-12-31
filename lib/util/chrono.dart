/// Le temps passé pour de vrai. Un téléphone posé sur la table finit par ne
/// plus compter : au-delà de [immobile] sans un geste, l'attente est perdue.
class Chrono {
  Chrono(this._maintenant);

  static const immobile = Duration(minutes: 3);

  final DateTime Function() _maintenant;
  Duration _total = Duration.zero;
  DateTime? _dernier;

  bool get tourne => _dernier != null;

  void partir() => _dernier ??= _maintenant();

  /// Un geste : la page est sous les yeux de quelqu'un.
  void bouger() {
    if (_dernier == null) return;
    _ajouter();
    _dernier = _maintenant();
  }

  void arreter() {
    _ajouter();
    _dernier = null;
  }

  Duration get total => _total;

  /// Rend le temps compté et repart de zéro.
  Duration prendre() {
    final d = _total;
    _total = Duration.zero;
    return d;
  }

  void _ajouter() {
    final dernier = _dernier;
    if (dernier == null) return;
    final d = _maintenant().difference(dernier);
    if (d > Duration.zero) _total += d < immobile ? d : immobile;
  }
}
