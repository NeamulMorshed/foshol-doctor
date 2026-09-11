import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';

// Returns the same scores for every image and remembers what it was asked.
final class ScriptedModel implements DiagnosisModel {
  ScriptedModel(this.modelVersion, this.scores);

  @override
  final String modelVersion;
  final Map<String, double> scores;
  final inputs = <ModelInput>[];

  @override
  Future<ModelScores> score(ModelInput input) async {
    inputs.add(input);
    return ModelScores(modelVersion: modelVersion, scores: scores);
  }
}

final class FakeSyncGateway implements SyncGateway {
  FakeSyncGateway(this.respond);

  final PushResult Function(List<CaseEvent> events) respond;
  final calls = <({DeviceId deviceId, List<CaseEvent> events})>[];

  @override
  Future<PushResult> push({
    required DeviceId deviceId,
    required List<CaseEvent> events,
  }) async {
    calls.add((deviceId: deviceId, events: events));
    return respond(events);
  }
}

PushResult acceptAll(List<CaseEvent> events) => PushResult(
  accepted: [
    for (final (i, event) in events.indexed)
      AcceptedEvent(eventId: event.eventId, serverSeq: i + 1, duplicate: false),
  ],
  rejected: const [],
);

// Serves the given pages in order and remembers each requested cursor.
final class FakePullGateway implements PullGateway {
  FakePullGateway(this.pages);

  final List<PullPage> pages;
  final cursors = <int>[];
  Object? failure;

  @override
  Future<PullPage> pull({required int cursor, required int limit}) async {
    cursors.add(cursor);
    if (failure case final error?) throw error;
    return pages.removeAt(0);
  }
}
