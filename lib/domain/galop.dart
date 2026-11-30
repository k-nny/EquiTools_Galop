/// Un Galop de cavalier FFE (1 à 7). Les Galops Poneys et de spécialité
/// arriveront en V2 avec une filière dédiée.
class Galop {
  const Galop(this.niveau) : assert(niveau >= 1 && niveau <= 7);

  final int niveau;

  String get id => 'cavalier-$niveau';

  String get libelle => 'Galop $niveau';

  static const List<Galop> cavalier = [
    Galop(1),
    Galop(2),
    Galop(3),
    Galop(4),
    Galop(5),
    Galop(6),
    Galop(7),
  ];

  @override
  bool operator ==(Object other) => other is Galop && other.niveau == niveau;

  @override
  int get hashCode => niveau.hashCode;

  @override
  String toString() => libelle;
}
