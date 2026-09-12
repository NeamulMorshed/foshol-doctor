import 'package:fd_application/fd_application.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/pack_photo.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import '../../diagnose/presentation/current_diagnosis.dart';

// The describe path (flows §7; row 11): the plant part, the closest symptom picture, then
// the pack's yes/no questions, one per screen, answered by tap (phase-2b decision P2b-9).
// The answers are written together at the end (DescribeCase).
class DescribeScreen extends ConsumerStatefulWidget {
  const DescribeScreen({super.key});

  @override
  ConsumerState<DescribeScreen> createState() => _DescribeScreenState();
}

class _DescribeScreenState extends ConsumerState<DescribeScreen> {
  String? _part;
  var _symptomChosen = false;
  String? _symptom;
  final _answers = <String, bool>{};
  var _busy = false;
  var _failed = false;

  Future<void> _finish() async {
    if (_busy) return;
    setState(() => _busy = true);
    DescribeOutcome? outcome;
    try {
      outcome = await ref.read(describeCaseProvider)(
        partId: _part!,
        symptomId: _symptom,
        answers: Map.of(_answers),
      );
    } catch (_) {
      // Said below, with a person to ask (F9).
    }
    if (!mounted) return;
    if (outcome case Described(:final caseId, :final result)) {
      ref
          .read(currentDiagnosisProvider.notifier)
          .set(
            PhotoDiagnosed(caseId: caseId, result: result, lessCertain: false),
          );
      context.pushReplacement(Routes.result);
    } else {
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  void _chooseSymptom(String? id) {
    if (_busy || _symptomChosen) return;
    setState(() {
      _symptom = id;
      _symptomChosen = true;
    });
    // No matching picture: the questions can't point anywhere, so none are asked.
    if (id == null) _finish();
  }

  void _answer(DescribeQuestionCopy question, bool yes, int total) {
    if (_busy || _answers.containsKey(question.id)) return;
    setState(() => _answers[question.id] = yes);
    if (_answers.length == total) _finish();
  }

  @override
  Widget build(BuildContext context) {
    final describe = ref.watch(activeCopyProvider).describe;
    if (describe == null || _failed) return _failedScreen();
    if (_part == null) return _partStep(describe);
    if (!_symptomChosen) return _symptomStep(describe);
    final question = describe.questions.firstWhere(
      (q) => !_answers.containsKey(q.id),
      orElse: () => describe.questions.last,
    );
    return _questionStep(question, describe.questions.length);
  }

  Widget _heading(String key) => FasolCard(
    speak: [key],
    child: SpokenText(
      key,
      style: Theme.of(context).textTheme.titleLarge,
      speakOnTap: true,
    ),
  );

  Widget _partStep(DescribeCopy describe) => SpokenScreen(
    key: const ValueKey('part'),
    lines: const [UiKeys.describePart],
    body: ListView(
      children: [
        _heading(UiKeys.describePart),
        const SizedBox(height: FasolSize.gap),
        for (final part in describe.parts)
          ChoiceTile(
            key: Key('part-${part.id}'),
            textKey: part.nameKey,
            icon: _icon(part.icon),
            onTap: () => setState(() => _part = part.id),
          ),
      ],
    ),
  );

  Widget _symptomStep(DescribeCopy describe) => SpokenScreen(
    key: const ValueKey('symptom'),
    lines: const [UiKeys.describeSymptom],
    body: ListView(
      children: [
        _heading(UiKeys.describeSymptom),
        const SizedBox(height: FasolSize.gap),
        for (final symptom in describe.symptomsFor(_part!))
          _SymptomTile(
            key: Key('symptom-${symptom.id}'),
            symptom: symptom,
            onTap: () => _chooseSymptom(symptom.id),
          ),
        ChoiceTile(
          key: const Key('symptom-none'),
          textKey: UiKeys.describeNone,
          icon: Icons.help_outline,
          onTap: () => _chooseSymptom(null),
        ),
      ],
    ),
  );

  Widget _questionStep(DescribeQuestionCopy question, int total) =>
      SpokenScreen(
        key: ValueKey('question-${question.id}'),
        lines: [question.key],
        body: ListView(
          children: [
            _heading(question.key),
            const SizedBox(height: FasolSize.pad),
            BigButton(
              key: const Key('answer-yes'),
              textKey: UiKeys.describeYes,
              icon: Icons.check_circle_outline,
              onPressed: _busy ? null : () => _answer(question, true, total),
            ),
            const SizedBox(height: FasolSize.gap),
            BigButton(
              key: const Key('answer-no'),
              textKey: UiKeys.describeNo,
              icon: Icons.cancel_outlined,
              primary: false,
              onPressed: _busy ? null : () => _answer(question, false, total),
            ),
          ],
        ),
      );

  Widget _failedScreen() => SpokenScreen(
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
        const SizedBox(height: 24),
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

  static IconData _icon(DescribeIcon icon) => switch (icon) {
    DescribeIcon.leaf => Icons.eco_outlined,
    DescribeIcon.stem => Icons.linear_scale,
    DescribeIcon.panicle => Icons.grain,
    DescribeIcon.wholePlant => Icons.grass,
  };
}

// A symptom picture and its words: one tap answers the screen (flows §7).
class _SymptomTile extends StatelessWidget {
  const _SymptomTile({super.key, required this.symptom, required this.onTap});

  final DescribeSymptomCopy symptom;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = FasolColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Material(
        color: c.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FasolSize.cardRadius),
          side: BorderSide(color: c.border),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(FasolSize.gap),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: FasolSize.gap,
              children: [
                PackPhotoFrame(symptom.imageUri, height: 140),
                SpokenText(
                  symptom.nameKey,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
