import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import '../../diagnose/presentation/current_diagnosis.dart';

// How widespread: one tap per nearby plant, 3 or 4 plants (PRD §10.5; row 16). Each
// plant is its own question. Skipping never blocks; it sets the urgency to "monitor".
class IncidenceScreen extends ConsumerStatefulWidget {
  const IncidenceScreen({super.key});

  @override
  ConsumerState<IncidenceScreen> createState() => _IncidenceScreenState();
}

class _IncidenceScreenState extends ConsumerState<IncidenceScreen> {
  final _answers = <bool>[];
  var _busy = false;

  int get _affected => _answers.where((a) => a).length;

  // [plant] is the plant number the tapped button was built for (1-based). A second,
  // synchronous tap on the same un-rebuilt button would otherwise double-count a plant
  // and skip a question the farmer never saw (F1).
  void _answer(bool affected, int plant) {
    if (_busy || plant != _answers.length + 1) return;
    setState(() => _answers.add(affected));
    if (_answers.length == Incidence.maxPlants) {
      _record(Incidence(checked: _answers.length, affected: _affected));
    }
  }

  Future<void> _record(Incidence incidence) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(handleCaseCommandProvider)(
        caseId: ref.read(currentDiagnosisProvider)!.caseId,
        profileId: ref.read(activeProfileProvider)!.id,
        command: RecordIncidence(incidence),
      );
    } catch (_) {
      // The result never waits on this (F9).
    }
    if (mounted) context.pushReplacement(Routes.result);
  }

  @override
  Widget build(BuildContext context) {
    final plant = _answers.length < Incidence.maxPlants
        ? _answers.length + 1
        : Incidence.maxPlants;
    final question = UiKeys.incidencePlant(plant);
    final lines = [if (plant == 1) UiKeys.incidenceIntro, question];
    return SpokenScreen(
      key: ValueKey(plant),
      lines: lines,
      body: ListView(
        children: [
          FasolCard(
            icon: Icons.grass,
            speak: lines,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: FasolSize.gap,
              children: [
                if (plant == 1)
                  const SpokenText(UiKeys.incidenceIntro, speakOnTap: true),
                SpokenText(
                  question,
                  style: Theme.of(context).textTheme.titleLarge,
                  speakOnTap: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: FasolSize.pad),
          BigButton(
            key: const Key('incidence-yes'),
            textKey: UiKeys.incidenceYes,
            icon: Icons.check_circle_outline,
            onPressed: _busy ? null : () => _answer(true, plant),
          ),
          const SizedBox(height: FasolSize.gap),
          BigButton(
            key: const Key('incidence-no'),
            textKey: UiKeys.incidenceNo,
            icon: Icons.cancel_outlined,
            primary: false,
            onPressed: _busy ? null : () => _answer(false, plant),
          ),
          if (_answers.length >= Incidence.minPlants) ...[
            const SizedBox(height: FasolSize.gap),
            BigButton(
              key: const Key('incidence-done'),
              textKey: UiKeys.incidenceDone,
              icon: Icons.done_all,
              primary: false,
              onPressed: _busy
                  ? null
                  : () => _record(
                      Incidence(checked: _answers.length, affected: _affected),
                    ),
            ),
          ],
          const SizedBox(height: FasolSize.gap),
          TextButton(
            key: const Key('incidence-skip'),
            onPressed: _busy ? null : () => _record(const Incidence.skipped()),
            child: const SpokenText(UiKeys.incidenceSkip),
          ),
        ],
      ),
    );
  }
}
