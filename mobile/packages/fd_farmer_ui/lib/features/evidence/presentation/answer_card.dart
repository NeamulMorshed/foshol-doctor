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
// look" and asks beneath it. Incidence shows the compact form above the first plant, so
// a "very sure" first photo still hears its answer before any question (PRD §10.4).
class AnswerCard extends ConsumerWidget {
  const AnswerCard({
    super.key,
    required this.result,
    this.leadKey,
    this.compact = false,
  });

  final InferenceResult result;

  // A line said before the name ("at first look"); none on incidence.
  final String? leadKey;

  // Just the name and the band, with the card's speaker beside them rather than on a
  // row of its own, and no certainty bar (that belongs to the evidence loop, row 15).
  // It keeps incidence's question and both its answers on a 360x640dp phone's screen.
  final bool compact;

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
    final lines = linesFor(result, copy, leadKey: leadKey);
    final band = BandPicture(
      filled: bandDots(result.band),
      labelKey: bandKey(result.band),
    );
    if (compact) {
      return FasolCard(
        key: const Key('answer-card'),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  if (problem != null)
                    SpokenText(
                      problem.nameKey,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  band,
                ],
              ),
            ),
            const SizedBox(width: 8),
            SpeakButton(lines: lines),
          ],
        ),
      );
    }
    return FasolCard(
      key: const Key('answer-card'),
      speak: lines,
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
          band,
          const SizedBox(height: FasolSize.gap),
          CertaintyBar(value: result.top.score, labelKey: UiKeys.askCertainty),
        ],
      ),
    );
  }
}
