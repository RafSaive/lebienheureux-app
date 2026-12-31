import '../util/html_text.dart';

class Category {
  const Category({
    required this.id,
    required this.name,
    required this.slug,
    this.count = 0,
    this.parent = 0,
    this.description = '',
    this.compteur = '',
    this.compteurLegende = '',
  });

  final int id;
  final String name;
  final String slug;
  final int count;
  final int parent;

  /// Pour un dossier : l'état des lieux et les questions ouvertes, en texte
  /// simple (voir [EtatDesLieux]).
  final String description;

  /// Le chiffre à retenir d'un dossier (« 15 bits ») et ce qu'il mesure.
  final String compteur;
  final String compteurLegende;

  factory Category.fromWp(Map<String, dynamic> json) {
    final meta = json['meta'];
    String lire(String cle) => meta is Map ? '${meta[cle] ?? ''}'.trim() : '';
    return Category(
      id: json['id'] as int,
      name: decodeEntities(json['name'] as String? ?? ''),
      slug: json['slug'] as String? ?? '',
      count: json['count'] as int? ?? 0,
      parent: json['parent'] as int? ?? 0,
      description: decodeEntities(json['description'] as String? ?? ''),
      compteur: decodeEntities(lire('lbn_compteur')),
      compteurLegende: decodeEntities(lire('lbn_compteur_legende')),
    );
  }

  factory Category.fromJson(Map<String, dynamic> json) => Category(
    id: json['id'] as int,
    name: json['name'] as String,
    slug: json['slug'] as String? ?? '',
    count: json['count'] as int? ?? 0,
    parent: json['parent'] as int? ?? 0,
    description: json['description'] as String? ?? '',
    compteur: json['compteur'] as String? ?? '',
    compteurLegende: json['compteurLegende'] as String? ?? '',
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'slug': slug,
    'count': count,
    'parent': parent,
    'description': description,
    'compteur': compteur,
    'compteurLegende': compteurLegende,
  };
}
