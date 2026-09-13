import 'dart:async';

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

// "How is your rice now?" with four picture answers (PRD §10.10; rows 24–25). It
// doesn't name the farmer or the field yet: neither has a name until Phase 3 (P2b-13).
class FollowUpScreen extends ConsumerStatefulWidget {
  const FollowUpScreen({super.key, required this.caseId});

  final CaseId caseId;

  @override
  ConsumerState<FollowUpScreen> createState() => _FollowUpScreenState();
}

class _FollowUpScreenState extends ConsumerState<FollowUpScreen> {
  var _open = false;
  Outcome? _answered;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    CaseState? state;
    try {
      state = (await ref.read(readCaseProvider)(widget.caseId)).state;
    } catch (_) {
      // Treated as nothing to ask (F9).
    }
    if (!mounted) return;
    // Nothing to ask: no follow-up, already answered, or closed (F8).
    if (state == null ||
        state.followUp == null ||
        state.outcome != null ||
        state.status != CaseStatus.open) {
      context.go(Routes.home);
      return;
    }
    setState(() => _open = true);
  }

  Future<void> _answer(Outcome outcome) async {
    if (_busy) return;
    setState(() => _busy = true);
    CaseOutcome? recorded;
    try {
      recorded = await ref.read(handleCaseCommandProvider)(
        caseId: widget.caseId,
        profileId: ref.read(activeProfileProvider)!.id,
        command: RecordOutcome(outcome),
      );
    } catch (_) {
      // Offered again below (F9).
    }
    if (!mounted) return;
    if (recorded is! CaseUpdated) {
      setState(() => _busy = false);
      return;
    }
    ref.read(syncTriggerProvider).syncSoon();
    ref.invalidate(dueFollowUpsProvider);
    unawaited(
      ref
          .read(rebuildRemindersProvider)()
          .then<void>((_) {}, onError: (Object _) {}),
    );
    setState(() => _answered = outcome);
  }

  @override
  Widget build(BuildContext context) {
    if (!_open) return const Scaffold(body: SizedBox.expand());
    return switch (_answered) {
      null => _question(),
      final outcome => _response(outcome),
    };
  }

  Widget _question() => SpokenScreen(
    key: const ValueKey('question'),
    lines: const [UiKeys.followUpQuestion],
    body: ListView(
      children: [
        FasolCard(
          icon: Icons.grass,
          speak: const [UiKeys.followUpQuestion],
          child: SpokenText(
            UiKeys.followUpQuestion,
            style: Theme.of(context).textTheme.titleLarge,
            speakOnTap: true,
          ),
        ),
        const SizedBox(height: FasolSize.gap),
        for (final outcome in Outcome.values)
          ChoiceTile(
            key: Key('outcome-${outcome.wire}'),
            textKey: UiKeys.followUpAnswer(outcome),
            icon: _icon(outcome),
            tone: outcome == Outcome.worse
                ? ChoiceTileTone.warn
                : ChoiceTileTone.accent,
            onTap: () => _answer(outcome),
          ),
      ],
    ),
  );

  Widget _response(Outcome outcome) {
    final line = UiKeys.outcomeResponse(outcome);
    final worse = outcome == Outcome.worse;
    final settled = outcome == Outcome.resolved || outcome == Outcome.improving;
    return SpokenScreen(
      key: ValueKey(outcome),
      lines: [line],
      body: ListView(
        children: [
          FasolCard(
            tone: worse ? CardTone.warn : CardTone.accent,
            speak: [line],
            child: SpokenText(
              line,
              style: Theme.of(context).textTheme.titleMedium,
              speakOnTap: true,
            ),
          ),
          const SizedBox(height: FasolSize.actionGap),
          if (outcome == Outcome.noChange) ...[
            BigButton(
              key: const Key('take-photo'),
              textKey: UiKeys.startPhoto,
              icon: Icons.photo_camera,
              onPressed: () => context.pushReplacement(
                Routes.capture,
                extra: CaptureRequest(followsCaseId: widget.caseId),
              ),
            ),
            const SizedBox(height: FasolSize.gap),
          ],
          BigButton(
            key: const Key('ask-person'),
            textKey: UiKeys.resultAskPerson,
            icon: Icons.call,
            primary: worse,
            onPressed: () => askAPerson(ref),
          ),
          const SizedBox(height: FasolSize.gap),
          BigButton(
            key: const Key('go-home'),
            textKey: UiKeys.goHome,
            icon: Icons.home_outlined,
            primary: settled,
            onPressed: () => context.go(Routes.home),
          ),
        ],
      ),
    );
  }

  static IconData _icon(Outcome outcome) => switch (outcome) {
    Outcome.resolved => Icons.sentiment_very_satisfied_outlined,
    Outcome.improving => Icons.trending_up,
    Outcome.noChange => Icons.trending_flat,
    Outcome.worse => Icons.trending_down,
  };
}
