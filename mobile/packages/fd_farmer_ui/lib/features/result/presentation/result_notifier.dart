import 'dart:async';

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
    this.incidence,
    this.provisional = false,
    this.outOfScopeCount = 0,
    this.moreAsk,
    this.disputed = false,
    this.newFollowUp,
    this.offerReminders = false,
    this.remindCardOpen = false,
  });

  final PhotoDiagnosed diagnosis;

  // The copy of the pack the case opened with (plan §3.2).
  final PackCopy copy;
  final TreatmentTemplate? treatment;
  final Set<String> doneSteps;

  // How widespread; null when it wasn't asked (not a named answer, or described).
  final Incidence? incidence;

  // The farmer stopped the loop before "very sure" (flows §5.5).
  final bool provisional;

  // A second out-of-scope answer in the case leads with a person (row 19).
  final int outOfScopeCount;

  // "Not sure" can still ask for this photo (phase-2b decision P2b-7).
  final EvidenceAsk? moreAsk;
  final bool disputed;

  // Set when this result scheduled the case's follow-up.
  final FollowUpScheduled? newFollowUp;

  // Reminders were off when the phone's first follow-up was scheduled: the result says
  // so, once (flows §0.6; P2b-14). Fixed for the screen's life, so its lines are spoken
  // once.
  final bool offerReminders;
  final bool remindCardOpen;

  ResultState copyWith({
    Set<String>? doneSteps,
    bool? disputed,
    bool? remindCardOpen,
  }) => ResultState(
    diagnosis: diagnosis,
    copy: copy,
    treatment: treatment,
    doneSteps: doneSteps ?? this.doneSteps,
    incidence: incidence,
    provisional: provisional,
    outOfScopeCount: outOfScopeCount,
    moreAsk: moreAsk,
    disputed: disputed ?? this.disputed,
    newFollowUp: newFollowUp,
    offerReminders: offerReminders,
    remindCardOpen: remindCardOpen ?? this.remindCardOpen,
  );
}

final resultProvider = AsyncNotifierProvider<ResultNotifier, ResultState>(
  ResultNotifier.new,
);

class ResultNotifier extends AsyncNotifier<ResultState> {
  var _disputing = false;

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
    final snapshot = await ref.read(readCaseProvider)(diagnosis.caseId);
    final step = diagnosis.result.abstainReason == AbstainReason.belowClassFloor
        ? await ref.read(nextDiagnosisStepProvider)(diagnosis.caseId)
        : null;
    final offer =
        shown.newFollowUp != null &&
        !await _remindersGranted() &&
        await _firstFollowUp(diagnosis.caseId);
    if (shown.newFollowUp != null) unawaited(_rebuildReminders());
    return ResultState(
      diagnosis: diagnosis,
      copy: copy,
      treatment: shown.treatment,
      doneSteps: shown.doneSteps,
      incidence: shown.incidence,
      provisional: shown.provisional,
      outOfScopeCount: snapshot.state.outOfScopeCount,
      moreAsk: step is ShowResult ? step.moreAsk : null,
      disputed: shown.disputed,
      newFollowUp: shown.newFollowUp,
      offerReminders: offer,
      remindCardOpen: offer,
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
      state = AsyncData(
        current.copyWith(doneSteps: {...current.doneSteps, stepKey}),
      );
      ref.read(syncTriggerProvider).syncSoon();
    }
  }

  // Whether the dispute is on record. A second tap records nothing more (F1).
  Future<bool> dispute() async {
    final current = state.requireValue;
    if (current.disputed) return true;
    if (_disputing) return false;
    _disputing = true;
    try {
      final outcome = await ref.read(handleCaseCommandProvider)(
        caseId: current.diagnosis.caseId,
        profileId: _profileId,
        command: const RaiseDispute(),
      );
      final recorded =
          outcome is CaseUpdated ||
          (outcome is CaseCommandRejected &&
              outcome.reason == CaseRejection.alreadyDisputed);
      if (recorded) {
        state = AsyncData(current.copyWith(disputed: true));
        ref.read(syncTriggerProvider).syncSoon();
      }
      return recorded;
    } finally {
      _disputing = false;
    }
  }

  // Closing the card (synchronously, below, before any await) is the permanent guard —
  // like `dispute()`'s `disputed` check above; `_remindersBusy` only covers the
  // in-flight window before that write lands (F1).
  var _remindersBusy = false;

  Future<void> allowReminders() async {
    final current = state.requireValue;
    if (!current.remindCardOpen || _remindersBusy) return;
    _remindersBusy = true;
    state = AsyncData(current.copyWith(remindCardOpen: false));
    try {
      await ref.read(notificationPermissionProvider).request();
    } catch (_) {
      // The Home card carries the follow-up anyway (F6).
    } finally {
      unawaited(_rebuildReminders());
      _remindersBusy = false;
    }
  }

  void notNow() {
    final current = state.requireValue;
    if (!current.remindCardOpen) return;
    state = AsyncData(current.copyWith(remindCardOpen: false));
  }

  Future<bool> _remindersGranted() async {
    try {
      return await ref.read(notificationPermissionProvider).granted();
    } catch (_) {
      return false;
    }
  }

  // Asked the first time a follow-up is scheduled (P2b-14). If the events can't be read,
  // ask: the card only closes, and the Home card carries the follow-up anyway (F6, F9).
  Future<bool> _firstFollowUp(CaseId caseId) async {
    try {
      return await ref.read(isFirstFollowUpProvider)(caseId);
    } catch (_) {
      return true;
    }
  }

  Future<void> _rebuildReminders() async {
    try {
      await ref.read(rebuildRemindersProvider)();
    } catch (_) {
      // Rebuilt again on the next app open (plan §3.2).
    }
  }
}
