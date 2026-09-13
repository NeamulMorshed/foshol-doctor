import 'package:fd_domain/fd_domain.dart';

import '../../content/ports/agronomy_rules.dart';
import '../../diagnosis/ports/model_registry.dart';
import '../pinned_case.dart';
import '../ports/case_event_store.dart';

// A case as its events say it stands, with the rules of the pack it's pinned to.
final class CaseSnapshot {
  const CaseSnapshot({
    required this.state,
    required this.contentVersion,
    required this.modelVersion,
    required this.rules,
  });

  final CaseState state;
  final String contentVersion;
  final String modelVersion;

  // Null when the case's pack isn't installed (F4).
  final CaseRules? rules;
}

final class ReadCase {
  const ReadCase({
    required this.store,
    required this.rules,
    required this.models,
    this.codec = const EventCodec(),
  });

  final CaseEventStore store;
  final AgronomyRules rules;
  final ModelRegistry models;
  final EventCodec codec;

  Future<CaseSnapshot> call(CaseId caseId) async {
    final pinned = await PinnedCase.load(
      store: store,
      codec: codec,
      caseId: caseId,
      activeContentVersion: rules.activeVersion,
      activeModelVersion: models.activeVersion,
    );
    return CaseSnapshot(
      state: pinned.state,
      contentVersion: pinned.contentVersion,
      modelVersion: pinned.modelVersion,
      rules: await rules.forVersion(pinned.contentVersion),
    );
  }
}
