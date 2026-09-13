import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/app/providers.dart';
import '../../../src/app/ui_keys.dart';
import '../../result/presentation/band.dart';
import 'certainty_bar.dart';

// The answer so far: the problem's name, its certainty as a picture and a word, and the
// rising-certainty bar (rows 13, 15). The provisional screen leads it with "at first
// look" and asks beneath it; incidence shows the name and band above the first plant,
// so a "very sure" first photo still hears its answer before any question (PRD §10.4).
class AnswerCard extends ConsumerWidget {
  const AnswerCard({
    super.key,
    required this.result,
    this.leadKey,
    this.withCertaintyBar = true,
  });

  final InferenceResult result;

  // A line said before the name ("at first look"); none on incidence.
  final String? leadKey;

  // The bar belongs to the evidence loop (row 15). Incidence leaves it out, to keep its
  // question and buttons on a small phone's screen.
  final bool withCertaintyBar;

  // What the card says, in order. A screen speaks these before its own lines.
  static List<String> linesFor(
    InferenceResult result,
    PackCopy copy, {
    String? leadKey,
  }) => [
    ?leadKey,
    if (copy.problem(result.top.problemId) case final problem?) problem.nameKey,
    bandKey(result.band),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copy = ref.watch(activeCopyProvider);
    final problem = copy.problem(result.top.problemId);
    return FasolCard(
      key: const Key('answer-card'),
      speak: linesFor(result, copy, leadKey: leadKey),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leadKey case final lead?)
            SpokenText(lead, textAlign: TextAlign.center, speakOnTap: true),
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
          if (withCertaintyBar) ...[
            const SizedBox(height: FasolSize.gap),
            CertaintyBar(
              value: result.top.score,
              labelKey: UiKeys.askCertainty,
            ),
          ],
        ],
      ),
    );
  }
}
