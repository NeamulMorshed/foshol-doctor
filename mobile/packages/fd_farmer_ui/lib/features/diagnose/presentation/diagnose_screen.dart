import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import '../../capture/presentation/captured_photo.dart';
import 'current_diagnosis.dart';

class DiagnoseScreen extends ConsumerStatefulWidget {
  const DiagnoseScreen({super.key, required this.photo});

  final CapturedPhoto photo;

  @override
  ConsumerState<DiagnoseScreen> createState() => _DiagnoseScreenState();
}

class _DiagnoseScreenState extends ConsumerState<DiagnoseScreen>
    with SingleTickerProviderStateMixin {
  // On-device inference is under ~2 s (PRD §20): a determinate bar, not a spinner
  // (flows §15).
  late final _progress = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..forward();
  var _failed = false;
  final _sincePhoto = Stopwatch()..start();

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    final request = widget.photo.request;
    final outcome = await ref.read(diagnosePhotoProvider)(
      imagePath: widget.photo.path,
      qualityProblems: widget.photo.problems,
      evidenceType: request?.evidenceType ?? EvidenceType.leafCloseup,
      caseId: request?.caseId,
      followsCaseId: request?.followsCaseId,
    );
    if (!mounted) return;
    switch (outcome) {
      case PhotoDiagnosed():
        ref.read(telemetryProvider).photoToAnswer(_sincePhoto.elapsed);
        ref.read(currentDiagnosisProvider.notifier).set(outcome);
        await _next(outcome.caseId);
      case PhotoFailed():
        setState(() => _failed = true);
    }
  }

  // The first answer is never gated (PRD §10.4): an ask, incidence, or the result.
  Future<void> _next(CaseId caseId) async {
    DiagnosisStep step = const ShowResult();
    try {
      step = await ref.read(nextDiagnosisStepProvider)(caseId);
    } catch (_) {
      // The result screen says what it can (F9).
    }
    if (!mounted) return;
    switch (step) {
      case AskForMore(:final ask):
        context.pushReplacement(Routes.provisional, extra: ask);
      case CheckIncidence():
        context.pushReplacement(Routes.incidence);
      case ShowResult():
        context.pushReplacement(Routes.result);
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return SpokenScreen(
        key: const ValueKey('failed'),
        lines: const [UiKeys.diagnoseFailed],
        body: ListView(
          children: [
            const FasolCard(
              tone: CardTone.warn,
              icon: Icons.error_outline,
              speak: [UiKeys.diagnoseFailed],
              child: SpokenText(UiKeys.diagnoseFailed, speakOnTap: true),
            ),
            const SizedBox(height: FasolSize.actionGap),
            BigButton(
              textKey: UiKeys.resultTryAgain,
              icon: Icons.photo_camera,
              onPressed: () => context.pushReplacement(Routes.capture),
            ),
            const SizedBox(height: FasolSize.gap),
            BigButton(
              textKey: UiKeys.resultAskPerson,
              icon: Icons.call,
              primary: false,
              onPressed: () => askAPerson(ref),
            ),
          ],
        ),
      );
    }
    return SpokenScreen(
      key: const ValueKey('looking'),
      lines: const [UiKeys.diagnoseLooking],
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FasolCard(
            tone: CardTone.alt,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SpokenText(
                  UiKeys.diagnoseLooking,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: FasolSize.pad),
                AnimatedBuilder(
                  animation: _progress,
                  builder: (_, _) => ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: _progress.value,
                      minHeight: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
