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

// "I'm not sure what this is": no ranked list below the floor, what to ask a person,
// and a person first (flows §5.9; row 18). One more photo while the case can still ask.
class NotSureView extends ConsumerStatefulWidget {
  const NotSureView({super.key, this.caseId, this.moreAsk});

  final CaseId? caseId;
  final EvidenceAsk? moreAsk;

  @override
  ConsumerState<NotSureView> createState() => _NotSureViewState();
}

class _NotSureViewState extends ConsumerState<NotSureView> {
  var _busy = false;

  Future<void> _oneMorePhoto(CaseId caseId, EvidenceAsk ask) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(handleCaseCommandProvider)(
        caseId: caseId,
        profileId: ref.read(activeProfileProvider)!.id,
        command: RequestEvidence(evidenceType: ask.evidenceType),
      );
    } catch (_) {
      // The photo still helps if it's taken (F9).
    }
    if (mounted) {
      context.pushReplacement(
        Routes.capture,
        extra: CaptureRequest(caseId: caseId, ask: ask),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final caseId = widget.caseId;
    final ask = widget.moreAsk;
    return SpokenScreen(
      lines: const [
        UiKeys.resultNotSure,
        UiKeys.unsureWhatToAsk,
        UiKeys.resultSaved,
      ],
      body: ListView(
        children: [
          if (ref.watch(showTestModelMarkerProvider)) ...[
            const TestModelMarker(),
            const SizedBox(height: FasolSize.gap),
          ],
          FasolCard(
            tone: CardTone.alt,
            speak: const [UiKeys.bandDontKnow, UiKeys.resultNotSure],
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BandPicture(filled: 0, labelKey: UiKeys.bandDontKnow),
                const SizedBox(height: FasolSize.gap),
                SpokenText(
                  UiKeys.resultNotSure,
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                  speakOnTap: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: FasolSize.gap),
          const FasolCard(
            icon: Icons.support_agent,
            speak: [UiKeys.unsureWhatToAsk],
            child: SpokenText(UiKeys.unsureWhatToAsk, speakOnTap: true),
          ),
          const SizedBox(height: FasolSize.actionGap),
          BigButton(
            key: const Key('ask-person'),
            textKey: UiKeys.resultAskPerson,
            icon: Icons.call,
            onPressed: () => askAPerson(ref),
          ),
          const SizedBox(height: FasolSize.gap),
          if (caseId != null && ask != null)
            BigButton(
              key: const Key('one-more-photo'),
              textKey: UiKeys.unsureOneMorePhoto,
              icon: Icons.add_a_photo_outlined,
              primary: false,
              onPressed: _busy ? null : () => _oneMorePhoto(caseId, ask),
            )
          else
            BigButton(
              key: const Key('try-again'),
              textKey: UiKeys.resultTryAgain,
              icon: Icons.photo_camera,
              primary: false,
              onPressed: () => context.pushReplacement(Routes.capture),
            ),
          const SizedBox(height: FasolSize.gap),
          BigButton(
            key: const Key('describe-instead'),
            textKey: UiKeys.startDescribe,
            icon: Icons.list_alt,
            primary: false,
            onPressed: () => context.pushReplacement(Routes.describe),
          ),
          const SizedBox(height: FasolSize.pad),
          const SavedLine(),
        ],
      ),
    );
  }
}

// "This doesn't look like a rice leaf": never guess (flows §5.10; row 19). Another photo
// stays in the same case; a second out-of-scope answer leads with a person.
class NotRiceView extends ConsumerWidget {
  const NotRiceView({super.key, this.caseId, this.second = false});

  final CaseId? caseId;
  final bool second;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final line = second ? UiKeys.oosSecond : UiKeys.resultNotRice;
    final askPerson = BigButton(
      key: const Key('ask-person'),
      textKey: UiKeys.resultAskPerson,
      icon: Icons.call,
      primary: second,
      onPressed: () => askAPerson(ref),
    );
    final tryAgain = BigButton(
      key: const Key('try-again'),
      textKey: UiKeys.resultTryAgain,
      icon: Icons.photo_camera,
      primary: !second,
      onPressed: () => context.pushReplacement(
        Routes.capture,
        extra: caseId == null ? null : CaptureRequest(caseId: caseId),
      ),
    );
    return SpokenScreen(
      lines: [line],
      body: ListView(
        children: [
          if (ref.watch(showTestModelMarkerProvider)) ...[
            const TestModelMarker(),
            const SizedBox(height: FasolSize.gap),
          ],
          FasolCard(
            tone: CardTone.alt,
            icon: Icons.help_outline,
            speak: [line],
            child: SpokenText(
              line,
              style: Theme.of(context).textTheme.headlineSmall,
              speakOnTap: true,
            ),
          ),
          const SizedBox(height: FasolSize.actionGap),
          if (second) ...[
            askPerson,
            const SizedBox(height: FasolSize.gap),
            tryAgain,
          ] else ...[
            tryAgain,
            const SizedBox(height: FasolSize.gap),
            BigButton(
              key: const Key('other-crop'),
              textKey: UiKeys.oosOtherCrop,
              icon: Icons.grass,
              primary: false,
              onPressed: () => context.push(Routes.otherCrop),
            ),
            const SizedBox(height: FasolSize.gap),
            askPerson,
          ],
        ],
      ),
    );
  }
}

// "Another crop": what this app knows, and the call centre (flows §5.10).
class OtherCropScreen extends ConsumerWidget {
  const OtherCropScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SpokenScreen(
    lines: const [UiKeys.oosOnlyRice],
    body: ListView(
      children: [
        const FasolCard(
          icon: Icons.grass,
          speak: [UiKeys.oosOnlyRice],
          child: SpokenText(UiKeys.oosOnlyRice, speakOnTap: true),
        ),
        const SizedBox(height: FasolSize.actionGap),
        BigButton(
          key: const Key('ask-person'),
          textKey: UiKeys.resultAskPerson,
          icon: Icons.call,
          onPressed: () => askAPerson(ref),
        ),
        const SizedBox(height: FasolSize.gap),
        BigButton(
          key: const Key('go-home'),
          textKey: UiKeys.goHome,
          icon: Icons.home_outlined,
          primary: false,
          onPressed: () => context.go(Routes.home),
        ),
      ],
    ),
  );
}

class HealthyView extends ConsumerWidget {
  const HealthyView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SpokenScreen(
    lines: const [UiKeys.resultHealthy, UiKeys.resultSaved],
    body: ListView(
      children: [
        if (ref.watch(showTestModelMarkerProvider)) ...[
          const TestModelMarker(),
          const SizedBox(height: FasolSize.gap),
        ],
        FasolCard(
          tone: CardTone.accent,
          speak: const [UiKeys.resultHealthy],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.eco_outlined,
                size: 64,
                color: FasolColors.of(context).accentStrong,
              ),
              const SizedBox(height: FasolSize.gap),
              SpokenText(
                UiKeys.resultHealthy,
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
                speakOnTap: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: FasolSize.actionGap),
        BigButton(
          key: const Key('ask-person'),
          textKey: UiKeys.resultAskPerson,
          icon: Icons.call,
          primary: false,
          onPressed: () => askAPerson(ref),
        ),
        const SizedBox(height: FasolSize.gap),
        BigButton(
          key: const Key('go-home'),
          textKey: UiKeys.goHome,
          icon: Icons.home_outlined,
          onPressed: () => context.go(Routes.home),
        ),
        const SizedBox(height: FasolSize.pad),
        const SavedLine(),
      ],
    ),
  );
}

// dev and staging only (phase-1b decision P1b-13): the answer came from the test model.
class TestModelMarker extends StatelessWidget {
  const TestModelMarker({super.key});

  @override
  Widget build(BuildContext context) => const StatusPill(
    textKey: UiKeys.testModel,
    icon: Icons.science_outlined,
    tone: PillTone.gold,
  );
}

// "Written in your field's khata" (PRD §10.7, part 12): quiet, at the bottom.
class SavedLine extends StatelessWidget {
  const SavedLine({super.key});

  @override
  Widget build(BuildContext context) => const StatusPill(
    textKey: UiKeys.resultSaved,
    icon: Icons.check_circle_outline,
    tone: PillTone.accent,
    speakOnTap: true,
  );
}
