import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/app/providers.dart';
import '../../diagnose/presentation/current_diagnosis.dart';

final class ResultState {
  const ResultState({
    required this.diagnosis,
    required this.copy,
    required this.treatment,
    required this.doneSteps,
  });

  final PhotoDiagnosed diagnosis;

  // The copy of the pack the case opened with (plan §3.2).
  final PackCopy copy;
  final TreatmentTemplate? treatment;
  final Set<String> doneSteps;

  ResultState withDone(String stepKey) => ResultState(
    diagnosis: diagnosis,
    copy: copy,
    treatment: treatment,
    doneSteps: {...doneSteps, stepKey},
  );
}

final resultProvider = AsyncNotifierProvider<ResultNotifier, ResultState>(
  ResultNotifier.new,
);

class ResultNotifier extends AsyncNotifier<ResultState> {
  ProfileId get _profileId => ref.read(activeProfileProvider)!.id;

  @override
  Future<ResultState> build() async {
    final diagnosis = ref.watch(currentDiagnosisProvider)!;
    final copy = (await ref
        .read(catalogueProvider)
        .forVersion(diagnosis.result.contentVersion))!;
    final shown = await ref.read(presentResultProvider)(
      caseId: diagnosis.caseId,
      profileId: _profileId,
      result: diagnosis.result,
    );
    ref.read(syncTriggerProvider).syncSoon();
    return ResultState(
      diagnosis: diagnosis,
      copy: copy,
      treatment: shown.treatment,
      doneSteps: shown.doneSteps,
    );
  }

  Future<void> markDone(String stepKey) async {
    final current = state.requireValue;
    final outcome = await ref.read(handleCaseCommandProvider)(
      caseId: current.diagnosis.caseId,
      profileId: _profileId,
      command: TakeAction(stepKey: stepKey),
    );
    if (outcome is CaseUpdated) {
      state = AsyncData(current.withDone(stepKey));
      ref.read(syncTriggerProvider).syncSoon();
    }
  }
}
