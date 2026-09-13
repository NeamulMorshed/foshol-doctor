import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import '../../result/presentation/band.dart';

// Khata is every diagnosis, automatically (amendment-04 G1 reversed 2026-09-13): this
// farmer's cases from ListCases (K1), newest first. Nothing here reopens an old case's
// full result (Phase 3, F4) — a row only opens the disease page, and only when it names
// one.
class KhataScreen extends ConsumerWidget {
  const KhataScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cases = switch (ref.watch(listCasesProvider)) {
      AsyncData(:final value) => value,
      // F9: a failing read is an empty khata, never a thrown error.
      AsyncError() => const <CaseSummary>[],
      _ => null,
    };
    // Built once the cases are known, so the lines are spoken once.
    if (cases == null) return const Scaffold(body: SizedBox.expand());
    if (cases.isEmpty) return const _EmptyKhata();
    return _KhataList(cases: cases);
  }
}

class _EmptyKhata extends StatelessWidget {
  const _EmptyKhata();

  @override
  Widget build(BuildContext context) => SpokenScreen(
    lines: const [UiKeys.khataIntro, UiKeys.khataEmpty],
    body: ListView(
      children: [
        const FasolCard(
          key: Key('khata-empty'),
          tone: CardTone.alt,
          icon: Icons.menu_book_outlined,
          speak: [UiKeys.khataEmpty],
          child: SpokenText(UiKeys.khataEmpty, speakOnTap: true),
        ),
        const SizedBox(height: FasolSize.actionGap),
        BigButton(
          key: const Key('khata-diagnose'),
          textKey: UiKeys.homeDiagnoseNow,
          icon: Icons.photo_camera,
          onPressed: () => context.push(Routes.start),
        ),
      ],
    ),
  );
}

class _KhataList extends ConsumerWidget {
  const _KhataList({required this.cases});

  final List<CaseSummary> cases;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copy = ref.watch(activeCopyProvider);
    return SpokenScreen(
      lines: const [UiKeys.khataIntro],
      // Newest first is already ListCases' order (K1): don't re-sort.
      body: ListView(
        children: [
          for (final c in cases) ...[
            _KhataRow(caseSummary: c, titleKey: _titleKeyFor(c, copy)),
            const SizedBox(height: FasolSize.gap),
          ],
        ],
      ),
    );
  }

  // In this order (task K4 amendment): a named problem always wins, even "healthy";
  // only a null problemId falls to "not rice" (out of scope) or "not sure".
  static String _titleKeyFor(CaseSummary c, PackCopy copy) {
    final problemId = c.problemId;
    if (problemId == healthyProblemId) return UiKeys.khataHealthy;
    if (problemId != null) {
      // A case pinned to a pack whose problem this pack no longer names says "not
      // sure" rather than crashing (F4).
      return copy.problem(problemId)?.nameKey ?? UiKeys.khataNotSure;
    }
    if (c.outOfScope) return UiKeys.khataNotRice;
    return UiKeys.khataNotSure;
  }
}

// No dates in v1: there's no spoken-date helper yet, so a row shows only its title,
// band and status — not when it was opened.
class _KhataRow extends StatelessWidget {
  const _KhataRow({required this.caseSummary, required this.titleKey});

  final CaseSummary caseSummary;
  final String titleKey;

  @override
  Widget build(BuildContext context) {
    final c = caseSummary;
    final statusKey = c.closed ? UiKeys.khataClosed : UiKeys.khataOpen;
    // Only a named problem opens the disease page (Phase 3, F4: nothing here reopens
    // an old case's full result). The other rows have no tap target at all, so
    // TalkBack doesn't announce a button that does nothing. Every row keeps its
    // FasolCard header speaker regardless — that's the repeat control (fix round 1):
    // on a tappable row it lives in the header, separate from the body's InkWell, so
    // tapping it says the row's words instead of navigating.
    final problemId = c.problemId;
    final tappable = problemId != null;
    final content = Padding(
      padding: const EdgeInsets.all(FasolSize.pad),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          SpokenText(
            titleKey,
            style: Theme.of(context).textTheme.titleMedium,
            speakOnTap: !tappable,
          ),
          BandPicture(filled: bandDots(c.band), labelKey: bandKey(c.band)),
          StatusPill(
            textKey: statusKey,
            icon: c.closed ? Icons.check_circle_outline : Icons.timelapse,
            tone: c.closed ? PillTone.neutral : PillTone.accent,
            speakOnTap: !tappable,
          ),
        ],
      ),
    );
    return FasolCard(
      key: Key('khata-row-${c.caseId}'),
      speak: [titleKey, bandKey(c.band), statusKey],
      child: tappable
          ? ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: InkWell(
                onTap: () => context.push(Routes.disease(problemId)),
                child: content,
              ),
            )
          : content,
    );
  }
}
