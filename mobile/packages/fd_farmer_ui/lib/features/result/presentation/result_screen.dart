import 'package:fd_domain/fd_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/app/copy_scope.dart';
import '../../../src/app/providers.dart';
import 'diagnosis_view.dart';
import 'other_answers.dart';
import 'result_notifier.dart';

class ResultScreen extends ConsumerWidget {
  const ResultScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final voice = ref.watch(voiceProvider);
    return switch (ref.watch(resultProvider)) {
      AsyncData(value: final result) => CopyScope(
        copy: result.copy,
        voice: voice,
        child: _answer(result),
      ),
      // Nothing to show honestly: say so, and offer a person (P1b-11).
      AsyncError() => const NotSureView(),
      _ => const Scaffold(body: SizedBox.expand()),
    };
  }

  // Low confidence and out-of-scope replace the result screen; they don't decorate it
  // (flows §5.9–5.10).
  Widget _answer(ResultState result) {
    final inference = result.diagnosis.result;
    final caseId = result.diagnosis.caseId;
    return switch (inference.abstainReason) {
      AbstainReason.outOfScope => NotRiceView(
        caseId: caseId,
        second: result.outOfScopeCount >= 2,
      ),
      AbstainReason.belowClassFloor => NotSureView(
        caseId: caseId,
        moreAsk: result.moreAsk,
      ),
      null when inference.top.problemId == healthyProblemId =>
        const HealthyView(),
      null => switch (result.copy.problem(inference.top.problemId)) {
        final problem? => DiagnosisView(result: result, problem: problem),
        null => NotSureView(caseId: caseId),
      },
    };
  }
}
