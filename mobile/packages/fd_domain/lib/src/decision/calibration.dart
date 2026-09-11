final class Calibration {
  const Calibration({
    required this.temperature,
    required this.defaultFloor,
    required this.verySureAt,
    required this.fairlySureAt,
    this.classFloors = const {},
    this.outOfScopeId = 'not_rice_leaf',
  });

  factory Calibration.fromJson(Map<String, Object?> json) {
    final bands = json['bands']! as Map<String, Object?>;
    final temperature = (json['temperature']! as num).toDouble();
    final verySure = (bands['very_sure']! as num).toDouble();
    final fairlySure = (bands['fairly_sure']! as num).toDouble();
    if (temperature <= 0) {
      throw ArgumentError.value(temperature, 'temperature', 'must be > 0');
    }
    if (fairlySure > verySure) {
      throw ArgumentError(
        'fairly_sure ($fairlySure) exceeds very_sure ($verySure)',
      );
    }
    return Calibration(
      temperature: temperature,
      defaultFloor: (json['default_floor']! as num).toDouble(),
      verySureAt: verySure,
      fairlySureAt: fairlySure,
      classFloors: {
        for (final entry
            in ((json['class_floors'] as Map?) ?? const {}).entries)
          entry.key as String: (entry.value as num).toDouble(),
      },
      outOfScopeId: (json['out_of_scope_id'] as String?) ?? 'not_rice_leaf',
    );
  }

  final double temperature;
  final double defaultFloor;
  final double verySureAt;
  final double fairlySureAt;
  final Map<String, double> classFloors;
  final String outOfScopeId;

  double floorFor(String problemId) => classFloors[problemId] ?? defaultFloor;
}
