import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/pack_photo.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';

// The active pack's treatment for a problem. The details page shows only its free
// steps (amendment-04 G5).
final diseaseTreatmentProvider =
    FutureProvider.family<TreatmentTemplate?, String>((ref, problemId) async {
      final rules = ref.watch(agronomyRulesProvider);
      final pack = await rules.forVersion(rules.activeVersion);
      return pack?.treatmentFor(problemId);
    });

// A disease, as the Gallery found it (amendment-04 §2.4). Not a diagnosis: no case and
// no confidence picture (G4). Only free steps (G5), and the call centre directly below
// the description (P2a-7).
class DiseaseScreen extends ConsumerWidget {
  const DiseaseScreen({super.key, required this.problemId});

  final String problemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copy = ref.watch(activeCopyProvider);
    final problem = copy.problem(problemId);
    if (problem == null) {
      return const SpokenScreen(
        lines: [UiKeys.galleryEmpty],
        body: SizedBox.shrink(),
      );
    }
    final description = problem.descriptionKey;
    final number = copy.callCentre;
    final treatment = ref.watch(diseaseTreatmentProvider(problemId)).value;
    final freeSteps = [
      for (final step in treatment?.steps ?? const <TreatmentStep>[])
        if (step.kind == StepKind.free) step,
    ];
    final text = Theme.of(context).textTheme;
    return SpokenScreen(
      lines: [
        problem.nameKey,
        UiKeys.diseaseMatched,
        if (description != null) description,
        if (number != null) UiKeys.diseaseCallCentre,
      ],
      body: ListView(
        children: [
          SpokenText(problem.nameKey, style: text.headlineSmall),
          if (problem.photos.isNotEmpty) ...[
            const SizedBox(height: FasolSize.gap),
            PackPhotoFrame(problem.photos.first.imageUri, height: 200),
          ],
          const SizedBox(height: FasolSize.gap),
          const FasolCard(
            tone: CardTone.gold,
            icon: Icons.photo_library_outlined,
            speak: [UiKeys.diseaseMatched],
            child: SpokenText(UiKeys.diseaseMatched, speakOnTap: true),
          ),
          if (description != null) ...[
            const SizedBox(height: FasolSize.gap),
            FasolCard(
              key: const Key('disease-description'),
              titleKey: UiKeys.diseaseAbout,
              icon: Icons.info_outline,
              speak: [UiKeys.diseaseAbout, description],
              child: SpokenText(description, speakOnTap: true),
            ),
          ],
          if (number != null) ...[
            const SizedBox(height: FasolSize.gap),
            FasolCard(
              key: const Key('disease-call-centre'),
              tone: CardTone.accent,
              icon: Icons.call,
              titleKey: UiKeys.diseaseCallCentre,
              speak: const [UiKeys.diseaseCallCentre],
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: FasolSize.gap,
                children: [
                  Text(
                    banglaNumerals(number),
                    key: const Key('call-centre-number'),
                    style: text.headlineMedium,
                  ),
                  BigButton(
                    key: const Key('call-centre'),
                    textKey: UiKeys.helpCallCentre,
                    icon: Icons.call,
                    // Always the call centre, never Phase 2c's escalation ladder (P2a-13).
                    onPressed: () => ref.read(dialerProvider).dial(number),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: FasolSize.gap),
          FasolCard(
            titleKey: UiKeys.resultTypicalSigns,
            speak: [UiKeys.resultTypicalSigns, ...problem.typicalSignsKeys],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final key in problem.typicalSignsKeys)
                  SpokenText(key, speakOnTap: true),
              ],
            ),
          ),
          if (freeSteps.isNotEmpty) ...[
            const SizedBox(height: FasolSize.gap),
            FasolCard(
              key: const Key('disease-first-steps'),
              titleKey: UiKeys.diseaseFirstSteps,
              speak: [
                UiKeys.diseaseFirstSteps,
                for (final step in freeSteps) step.key,
              ],
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: FasolSize.gap,
                children: [
                  for (final (i, step) in freeSteps.indexed)
                    NumberedStep(
                      number: i + 1,
                      child: SpokenText(step.key, speakOnTap: true),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: FasolSize.gap),
          const SpokenText(UiKeys.diseaseMedicine, speakOnTap: true),
          const SizedBox(height: FasolSize.pad),
          BigButton(
            key: const Key('take-photo'),
            textKey: UiKeys.diseaseTakePhoto,
            icon: Icons.photo_camera,
            primary: false,
            onPressed: () => context.push(Routes.capture),
          ),
        ],
      ),
    );
  }
}
