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

// Answers each photo with the next scores in turn, then repeats the last.
final class SequencedModel implements DiagnosisModel {
  SequencedModel(this.modelVersion, this.answers);

  @override
  final String modelVersion;
  final List<Map<String, double>> answers;
  final inputs = <ModelInput>[];

  @override
  Future<ModelScores> score(ModelInput input) async {
    inputs.add(input);
    final i = inputs.length - 1;
    return ModelScores(
      modelVersion: modelVersion,
      scores: answers[i < answers.length ? i : answers.length - 1],
    );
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

// Creates an upload URL for new media, remembers what it uploaded, and can fail.
final class FakeMediaGateway implements MediaGateway {
  FakeMediaGateway({this.failAfter, this.missing = const {}});

  // Throws SyncFailure (after creating the upload) once this many have uploaded.
  final int? failAfter;
  final Set<EventId> missing;
  final uploaded = <EventId>[];

  @override
  Future<void> upload(
    PendingMedia media, {
    required Future<void> Function(Uri uploadUrl) onCreated,
  }) async {
    if (missing.contains(media.evidenceId)) {
      throw MediaFileMissing(media.evidenceId);
    }
    if (media.uploadUrl == null) {
      await onCreated(
        Uri.parse('http://tus.test/v1/media/${media.evidenceId}'),
      );
    }
    if (uploaded.length == failAfter) throw const SyncFailure('offline');
    uploaded.add(media.evidenceId);
  }
}
