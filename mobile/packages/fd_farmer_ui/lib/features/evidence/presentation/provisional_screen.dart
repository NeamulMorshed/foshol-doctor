import 'dart:async';

import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/pack_photo.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import '../../capture/presentation/captured_photo.dart';
import '../../diagnose/presentation/current_diagnosis.dart';
import '../../result/presentation/other_answers.dart';
import 'answer_card.dart';

// The first answer, shown at once (PRD §10.4), with the one photo that would make it
// surer (rows 13–15). The farmer can stop here with "থাক" (flows §5.5).
class ProvisionalScreen extends ConsumerStatefulWidget {
  const ProvisionalScreen({super.key, required this.ask});

  final EvidenceAsk ask;

  @override
  ConsumerState<ProvisionalScreen> createState() => _ProvisionalScreenState();
}

class _ProvisionalScreenState extends ConsumerState<ProvisionalScreen> {
  var _busy = false;

  // Whether showing the ask is on record yet. Until it is, "থাক" could skip an ask the
  // case doesn't have, so both ask buttons wait for it (F1).
  var _recorded = false;

  PhotoDiagnosed get _diagnosis => ref.read(currentDiagnosisProvider)!;

  ProfileId get _profileId => ref.read(activeProfileProvider)!.id;

  @override
  void initState() {
    super.initState();
    unawaited(_recordAsk());
  }

  // Showing the ask records it. The decider records nothing for a second showing, so a
  // rebuilt screen never spends another of the three asks (F1).
  Future<void> _recordAsk() async {
    try {
      await ref.read(handleCaseCommandProvider)(
        caseId: _diagnosis.caseId,
        profileId: _profileId,
        command: RequestEvidence(evidenceType: widget.ask.evidenceType),
      );
    } catch (_) {
      // The photo still helps if it's taken; nothing to show the farmer (F9).
    }
    // Recorded or not, the farmer goes on from here (F9).
    if (mounted) setState(() => _recorded = true);
  }

  void _take() {
    if (_busy || !_recorded) return;
    setState(() => _busy = true);
    context.pushReplacement(
      Routes.capture,
      extra: CaptureRequest(caseId: _diagnosis.caseId, ask: widget.ask),
    );
  }

  Future<void> _enough() async {
    if (_busy || !_recorded) return;
    setState(() => _busy = true);
    var next = Routes.result;
    try {
      final caseId = _diagnosis.caseId;
      await ref.read(handleCaseCommandProvider)(
        caseId: caseId,
        profileId: _profileId,
        command: const SkipEvidence(),
      );
      if (await ref.read(nextDiagnosisStepProvider)(caseId) is CheckIncidence) {
        next = Routes.incidence;
      }
    } catch (_) {
      // The result screen says what it can (F9).
    }
    if (mounted) context.pushReplacement(next);
  }

  @override
  Widget build(BuildContext context) {
    final result = ref.watch(currentDiagnosisProvider)!.result;
    final copy = ref.watch(activeCopyProvider);
    final example = copy.imageUri(widget.ask.exampleKey);
    final answer = AnswerCard.linesFor(
      result,
      copy,
      leadKey: UiKeys.provisionalFirstLook,
    );
    return SpokenScreen(
      lines: [...answer, UiKeys.askOneMore, widget.ask.promptKey],
      body: ListView(
        children: [
          if (ref.watch(showTestModelMarkerProvider)) ...[
            const TestModelMarker(),
            const SizedBox(height: FasolSize.gap),
          ],
          AnswerCard(result: result, leadKey: UiKeys.provisionalFirstLook),
          const SizedBox(height: FasolSize.gap),
          // The question and its primary answer (ask-take) sit above the fold on a
          // 360x640dp phone with insets; "থাক" (ask-enough) is the decline, one short
          // scroll below it — the same allowance the incidence screen's skip has.
          // Bringing "থাক" above the fold too would mean dropping the certainty bar or
          // the "at first look" lead from AnswerCard above, which is the owner's product
          // call, not this pass's — so AnswerCard stays as it is (measured: A2 take
          // two/final, task-k5-report.md).
          FasolCard(
            key: const Key('ask-card'),
            tone: CardTone.alt,
            icon: Icons.add_a_photo_outlined,
            titleKey: UiKeys.askOneMore,
            speak: [UiKeys.askOneMore, widget.ask.promptKey],
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: FasolSize.gap,
              children: [
                SpokenText(widget.ask.promptKey, speakOnTap: true),
                BigButton(
                  key: const Key('ask-take'),
                  textKey: UiKeys.askTake,
                  icon: Icons.photo_camera,
                  onPressed: _busy || !_recorded ? null : _take,
                ),
                BigButton(
                  key: const Key('ask-enough'),
                  textKey: UiKeys.askEnough,
                  icon: Icons.check,
                  primary: false,
                  onPressed: _busy || !_recorded ? null : _enough,
                ),
                if (example != null) PackPhotoFrame(example, height: 140),
                const SpokenText(UiKeys.askExample),
              ],
            ),
          ),
          const SizedBox(height: FasolSize.pad),
          BigButton(
            key: const Key('ask-person'),
            textKey: UiKeys.resultAskPerson,
            icon: Icons.call,
            primary: false,
            onPressed: () => askAPerson(ref),
          ),
        ],
      ),
    );
  }
}
