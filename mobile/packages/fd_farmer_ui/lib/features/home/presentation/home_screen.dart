import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import '../../shell/presentation/sync_status_badge.dart';

// Home answers "is there anything I need to do now, and if not, how do I start?"
// (flows §4). A due follow-up comes first (row 5); Phase 3 adds the other ranked cards.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final followUps = switch (ref.watch(dueFollowUpsProvider)) {
      AsyncData(:final value) => value,
      AsyncError() => const <FollowUpCase>[],
      _ => null,
    };
    // Built once the follow-ups are known, so the lines are spoken once.
    if (followUps == null) return const Scaffold(body: SizedBox.expand());
    return SpokenScreen(
      lines: [
        if (followUps.isNotEmpty) UiKeys.homeFollowUpDue,
        UiKeys.homeAllClear,
        UiKeys.homeTip,
      ],
      actions: const [SyncStatusBadge()],
      body: ListView(
        children: [
          if (followUps.isNotEmpty) ...[
            _FollowUpCard(caseId: followUps.first.caseId),
            const SizedBox(height: FasolSize.gap),
          ],
          FasolCard(
            tone: CardTone.accent,
            icon: Icons.check_circle_outline,
            speak: const [UiKeys.homeAllClear],
            child: SpokenText(
              UiKeys.homeAllClear,
              style: Theme.of(context).textTheme.titleMedium,
              speakOnTap: true,
            ),
          ),
          const SizedBox(height: FasolSize.gap),
          const FasolCard(
            tone: CardTone.alt,
            icon: Icons.lightbulb_outline,
            speak: [UiKeys.homeTip],
            child: SpokenText(UiKeys.homeTip, speakOnTap: true),
          ),
          const SizedBox(height: FasolSize.actionGap),
          BigButton(
            key: const Key('diagnose-now'),
            textKey: UiKeys.homeDiagnoseNow,
            icon: Icons.photo_camera,
            onPressed: () => context.push(Routes.start),
          ),
        ],
      ),
    );
  }
}

// The due follow-up's card: one open button, guarded against a double tap opening the
// question twice (F1) — disabled while the push is in flight, and re-enabled once the
// farmer comes back to Home.
class _FollowUpCard extends StatefulWidget {
  const _FollowUpCard({required this.caseId});

  final CaseId caseId;

  @override
  State<_FollowUpCard> createState() => _FollowUpCardState();
}

class _FollowUpCardState extends State<_FollowUpCard> {
  var _opening = false;

  Future<void> _open() async {
    if (_opening) return;
    setState(() => _opening = true);
    await context.push(Routes.followUp(widget.caseId));
    if (mounted) setState(() => _opening = false);
  }

  @override
  Widget build(BuildContext context) => FasolCard(
    key: const Key('follow-up-card'),
    tone: CardTone.gold,
    icon: Icons.notifications_active_outlined,
    speak: const [UiKeys.homeFollowUpDue],
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: FasolSize.gap,
      children: [
        SpokenText(
          UiKeys.homeFollowUpDue,
          style: Theme.of(context).textTheme.titleMedium,
          speakOnTap: true,
        ),
        BigButton(
          key: const Key('follow-up-open'),
          textKey: UiKeys.followUpQuestion,
          icon: Icons.arrow_forward,
          onPressed: _opening ? null : _open,
        ),
      ],
    ),
  );
}
