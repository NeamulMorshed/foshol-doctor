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
import '../../result/presentation/band.dart';
import '../../result/presentation/other_answers.dart';
import 'certainty_bar.dart';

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
  }

  void _take() {
    if (_busy) return;
    setState(() => _busy = true);
    context.pushReplacement(
      Routes.capture,
      extra: CaptureRequest(caseId: _diagnosis.caseId, ask: widget.ask),
    );
  }

  Future<void> _enough() async {
    if (_busy) return;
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
    final problem = copy.problem(result.top.problemId);
    final example = copy.imageUri(widget.ask.exampleKey);
    final answer = [
      UiKeys.provisionalFirstLook,
      if (problem != null) problem.nameKey,
      bandKey(result.band),
    ];
    return SpokenScreen(
      lines: [...answer, UiKeys.askOneMore, widget.ask.promptKey],
      body: ListView(
        children: [
          if (ref.watch(showTestModelMarkerProvider)) ...[
            const TestModelMarker(),
            const SizedBox(height: FasolSize.gap),
          ],
          FasolCard(
            speak: answer,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SpokenText(
                  UiKeys.provisionalFirstLook,
                  textAlign: TextAlign.center,
                  speakOnTap: true,
                ),
                if (problem != null)
                  SpokenText(
                    problem.nameKey,
                    style: Theme.of(context).textTheme.headlineMedium,
                    textAlign: TextAlign.center,
                    speakOnTap: true,
                  ),
                const SizedBox(height: 8),
                BandPicture(
                  filled: bandDots(result.band),
                  labelKey: bandKey(result.band),
                ),
                const SizedBox(height: FasolSize.gap),
                CertaintyBar(
                  value: result.top.score,
                  labelKey: UiKeys.askCertainty,
                ),
              ],
            ),
          ),
          const SizedBox(height: FasolSize.gap),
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
                if (example != null) PackPhotoFrame(example, height: 180),
                const SpokenText(UiKeys.askExample),
                SpokenText(widget.ask.promptKey, speakOnTap: true),
              ],
            ),
          ),
          const SizedBox(height: FasolSize.pad),
          BigButton(
            key: const Key('ask-take'),
            textKey: UiKeys.askTake,
            icon: Icons.photo_camera,
            onPressed: _busy ? null : _take,
          ),
          const SizedBox(height: FasolSize.gap),
          BigButton(
            key: const Key('ask-enough'),
            textKey: UiKeys.askEnough,
            icon: Icons.check,
            primary: false,
            onPressed: _busy ? null : _enough,
          ),
          const SizedBox(height: FasolSize.gap),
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
