import 'package:fd_domain/fd_domain.dart';

import '../../cases/use_cases/field_for.dart';
import '../../cases/use_cases/handle_case_command.dart';
import '../../content/ports/agronomy_rules.dart';
import '../../profiles/ports/profile_store.dart';
import '../../shared/ports/id_generator.dart';
import '../ports/model_registry.dart';

sealed class DescribeOutcome {
  const DescribeOutcome();
}

final class Described extends DescribeOutcome {
  const Described({required this.caseId, required this.result});

  final CaseId caseId;
  final InferenceResult result;
}

enum DescribeFailure {
  noProfile,
  contentPackMissing,
  noDescribeRules,
  rejected,
}

final class DescribeFailed extends DescribeOutcome {
  const DescribeFailed(this.reason);

  final DescribeFailure reason;
}

// The describe path, from its answers to an answer capped at "fairly sure" (flows §7;
// phase-2b decision P2b-9). The answers are written together at the end, so a farmer
// who gives up halfway leaves no half-open case (F2).
final class DescribeCase {
  const DescribeCase({
    required this.profiles,
    required this.ids,
    required this.cases,
    required this.rules,
    required this.models,
  });

  final ProfileStore profiles;
  final IdGenerator ids;
  final HandleCaseCommand cases;
  final AgronomyRules rules;
  final ModelRegistry models;

  Future<DescribeOutcome> call({
    required String partId,
    String? symptomId,
    Map<String, bool> answers = const {},
    // The case a "no change" follow-up is checking again, when that check had no photo.
    CaseId? followsCaseId,
  }) async {
    final profile = await profiles.activeProfile();
    if (profile == null) return const DescribeFailed(DescribeFailure.noProfile);
    final contentVersion = rules.activeVersion;
    final caseRules = await rules.forVersion(contentVersion);
    if (caseRules == null) {
      return const DescribeFailed(DescribeFailure.contentPackMissing);
    }
    final describe = caseRules.describe;
    if (describe == null) {
      return const DescribeFailed(DescribeFailure.noDescribeRules);
    }
    final outOfScopeId =
        (await models.forVersion(
          models.activeVersion,
        ))?.calibration.outOfScopeId ??
        'not_rice_leaf';
    // With no matching picture, the questions can't point anywhere (P2b-9).
    final asked = symptomId == null ? const <String, bool>{} : answers;
    final result = DescribeScorer(
      rules: describe,
      contentVersion: contentVersion,
      candidateIds: {
        for (final id in caseRules.problemIds)
          if (id != outOfScopeId) id,
      },
    ).score(symptomId: symptomId, answers: asked);

    final caseId = ids.newCaseId();
    final field = await fieldFor(profiles, ids, profile);
    final commands = <CaseCommand>[
      OpenCase(
        cropId: profile.cropId,
        unionId: profile.unionId,
        fieldId: field.id,
        followsCaseId: followsCaseId,
      ),
      AnswerContext(ContextAnswered.part(partId)),
      AnswerContext(
        ContextAnswered.symptom(symptomId ?? ContextAnswered.noSymptom),
      ),
      for (final question in describe.questions)
        if (asked[question.id] case final answer?)
          AnswerContext(ContextAnswered.question(question.id, answer: answer)),
      RecordInference(result),
    ];
    for (final command in commands) {
      if (await cases(caseId: caseId, profileId: profile.id, command: command)
          is! CaseUpdated) {
        return const DescribeFailed(DescribeFailure.rejected);
      }
    }
    return Described(caseId: caseId, result: result);
  }
}
