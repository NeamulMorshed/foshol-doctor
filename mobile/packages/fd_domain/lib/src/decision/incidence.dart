enum Urgency {
  spreading('spreading'),
  somePlants('some_plants'),
  notSpreading('not_spreading'),
  monitor('monitor');

  const Urgency(this.wire);

  final String wire;
}

// How widespread the problem is: one tap per nearby plant (PRD §10.5). Skipping never
// blocks the result; the urgency becomes "monitor" (phase-2b decision P2b-6).
final class Incidence {
  Incidence({required int this.checked, required int this.affected}) {
    if (checked! < minPlants || checked! > maxPlants) {
      throw ArgumentError.value(
        checked,
        'checked',
        'must be $minPlants to $maxPlants',
      );
    }
    if (affected! < 0 || affected! > checked!) {
      throw ArgumentError.value(affected, 'affected', 'must be 0 to $checked');
    }
  }

  const Incidence.skipped() : checked = null, affected = null;

  static const minPlants = 3;
  static const maxPlants = 4;

  final int? checked;
  final int? affected;

  bool get skipped => checked == null;

  Urgency get urgency => switch ((checked, affected)) {
    (final c?, final a?) when a == 0 && c > 0 => Urgency.notSpreading,
    (final c?, final a?) when a * 2 >= c => Urgency.spreading,
    (_?, _?) => Urgency.somePlants,
    _ => Urgency.monitor,
  };

  @override
  bool operator ==(Object other) =>
      other is Incidence &&
      other.checked == checked &&
      other.affected == affected;

  @override
  int get hashCode => Object.hash(checked, affected);

  @override
  String toString() =>
      skipped ? 'Incidence.skipped()' : 'Incidence($affected of $checked)';
}
