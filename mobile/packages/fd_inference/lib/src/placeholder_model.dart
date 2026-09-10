import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';

final class PlaceholderModel implements DiagnosisModel {
  PlaceholderModel({
    required this.modelVersion,
    required List<ModelScores> script,
  }) : _script = List.unmodifiable(script) {
    if (_script.isEmpty) {
      throw ArgumentError.value(script, 'script', 'must not be empty');
    }
  }

  factory PlaceholderModel.fromJson(Map<String, Object?> json) {
    final version = json['model_version']! as String;
    return PlaceholderModel(
      modelVersion: version,
      script: [
        for (final step in json['script']! as List)
          ModelScores.fromJson(
            step as Map<String, Object?>,
            modelVersion: version,
          ),
      ],
    );
  }

  @override
  final String modelVersion;
  final List<ModelScores> _script;
  var _next = 0;

  @override
  Future<ModelScores> score(ModelInput input) async {
    final scores = _script[_next % _script.length];
    _next++;
    return scores;
  }
}
