import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import 'first_run_notifier.dart';

class FirstRunScreen extends ConsumerWidget {
  const FirstRunScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(firstRunProvider);
    final flow = ref.read(firstRunProvider.notifier);
    return switch (state.step) {
      FirstRunStep.role => SpokenScreen(
        key: const ValueKey(FirstRunStep.role),
        lines: const [UiKeys.firstRunRole],
        body: ListView(
          children: [
            const _Question(UiKeys.firstRunRole, icon: Icons.person_outline),
            ChoiceTile(
              textKey: UiKeys.firstRunRoleFarmer,
              icon: Icons.agriculture,
              onTap: () => flow.chooseRole(ProfileRole.farmer),
            ),
            ChoiceTile(
              textKey: UiKeys.firstRunRoleHelper,
              icon: Icons.groups,
              onTap: () => flow.chooseRole(ProfileRole.helper),
            ),
          ],
        ),
      ),
      FirstRunStep.district => _places(
        FirstRunStep.district,
        UiKeys.firstRunDistrict,
        ref.read(activeCopyProvider).districts,
        flow.chooseDistrict,
      ),
      FirstRunStep.upazila => _places(
        FirstRunStep.upazila,
        UiKeys.firstRunUpazila,
        state.district!.children,
        flow.chooseUpazila,
      ),
      FirstRunStep.union => _places(
        FirstRunStep.union,
        UiKeys.firstRunUnion,
        state.upazila!.children,
        flow.chooseUnion,
      ),
      FirstRunStep.camera => SpokenScreen(
        key: const ValueKey(FirstRunStep.camera),
        lines: const [UiKeys.firstRunCamera],
        body: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const _Question(
              UiKeys.firstRunCamera,
              icon: Icons.photo_camera_outlined,
            ),
            Center(
              child: Container(
                width: 128,
                height: 128,
                decoration: BoxDecoration(
                  color: FasolColors.of(context).accentSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.photo_camera,
                  size: 64,
                  color: FasolColors.of(context).accentStrong,
                ),
              ),
            ),
            const SizedBox(height: FasolSize.actionGap),
            BigButton(
              textKey: UiKeys.allow,
              icon: Icons.check,
              onPressed: () {
                context.go(Routes.home);
                context.push(Routes.capture);
              },
            ),
            const SizedBox(height: 12),
            BigButton(
              textKey: UiKeys.notNow,
              icon: Icons.close,
              primary: false,
              onPressed: () => context.go(Routes.home),
            ),
          ],
        ),
      ),
    };
  }

  Widget _places(
    FirstRunStep step,
    String questionKey,
    List<Place> places,
    void Function(Place) choose,
  ) => SpokenScreen(
    key: ValueKey(step),
    lines: [questionKey],
    body: ListView(
      children: [
        _Question(questionKey, icon: Icons.place_outlined),
        for (final place in places)
          ChoiceTile(
            textKey: place.nameKey,
            icon: Icons.place_outlined,
            onTap: () => choose(place),
          ),
      ],
    ),
  );
}

// The screen's one question, shown as well as spoken (for a helper who reads) — the same
// spoken-card shape every other question screen uses (describe_screen.dart's _heading).
class _Question extends StatelessWidget {
  const _Question(this.textKey, {required this.icon});

  final String textKey;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: FasolCard(
      icon: icon,
      speak: [textKey],
      child: SpokenText(
        textKey,
        style: Theme.of(context).textTheme.headlineSmall,
        speakOnTap: true,
      ),
    ),
  );
}
