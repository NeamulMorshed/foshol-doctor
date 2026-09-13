import 'package:fd_application/fd_application.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';

// Staff only: connect this phone to the server with a BRAC enrolment code
// (phase-1b decision P1b-15). Outside the farmer's core loop, so a text field is fine.
// Khata sits here until Phase 3 builds it (amendment-04 G1); settings and profiles are Phase 3.
class MeScreen extends ConsumerStatefulWidget {
  const MeScreen({super.key});

  @override
  ConsumerState<MeScreen> createState() => _MeScreenState();
}

class _MeScreenState extends ConsumerState<MeScreen> {
  late final TextEditingController _code;
  bool? _enrolled;
  var _connecting = false;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    _code = TextEditingController(text: ref.read(enrolmentCodeProvider));
    ref
        .read(deviceEnrolmentProvider)
        .isEnrolled()
        .then(
          (enrolled) {
            if (mounted) setState(() => _enrolled = enrolled);
          },
          // A sealed secret this device can't open (Task 11 review finding 2) is
          // not enrolled either: show the connect form rather than stick on the
          // blank loading screen forever.
          onError: (_) {
            if (mounted) setState(() => _enrolled = false);
          },
        );
  }

  Future<void> _connect() async {
    setState(() {
      _connecting = true;
      _failed = false;
    });
    try {
      final outcome = await ref.read(connectDeviceProvider)(_code.text);
      if (!mounted) return;
      setState(() {
        _enrolled = outcome is Connected;
        _failed = outcome is! Connected;
      });
      if (outcome is Connected) {
        ref.read(syncTriggerProvider).syncSoon();
      } else {
        final scope = SpokenScope.of(context);
        scope.voice.say(scope.line(UiKeys.helpConnectFailed));
      }
    } finally {
      // ConnectDevice turns everything it knows about into a ConnectOutcome, but
      // the button must never stay stuck on "connecting" (Task 11 review finding 2).
      if (mounted) setState(() => _connecting = false);
    }
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enrolled = _enrolled;
    if (enrolled == null) return const Scaffold(body: SizedBox.expand());
    if (enrolled) {
      return SpokenScreen(
        key: const ValueKey('connected'),
        lines: const [UiKeys.helpConnected],
        body: ListView(
          children: [
            const _KhataRow(),
            const SizedBox(height: FasolSize.gap),
            const FasolCard(
              tone: CardTone.accent,
              icon: Icons.verified_outlined,
              speak: [UiKeys.helpConnected],
              child: SpokenText(UiKeys.helpConnected),
            ),
          ],
        ),
      );
    }
    return SpokenScreen(
      key: const ValueKey('connect-screen'),
      lines: const [UiKeys.helpConnect],
      body: ListView(
        children: [
          const _KhataRow(),
          const SizedBox(height: FasolSize.gap),
          SpokenText(
            UiKeys.helpConnect,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: FasolSize.pad),
          const SpokenText(UiKeys.helpCode, speakOnTap: true),
          const SizedBox(height: 8),
          TextField(
            key: const Key('enrolment-code'),
            controller: _code,
            autocorrect: false,
            enableSuggestions: false,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: FasolSize.pad),
          BigButton(
            key: const Key('connect'),
            textKey: _connecting ? UiKeys.helpConnecting : UiKeys.helpConnect,
            icon: Icons.link,
            onPressed: _connecting ? null : _connect,
          ),
          if (_failed) ...[
            const SizedBox(height: FasolSize.gap),
            const FasolCard(
              tone: CardTone.warn,
              icon: Icons.error_outline,
              speak: [UiKeys.helpConnectFailed],
              child: SpokenText(UiKeys.helpConnectFailed, speakOnTap: true),
            ),
          ],
        ],
      ),
    );
  }
}

// Khata's labelled card, never placeholder data (amendment-04 G1, flows §15).
class _KhataRow extends StatelessWidget {
  const _KhataRow();

  @override
  Widget build(BuildContext context) => ChoiceTile(
    key: const Key('me-khata'),
    textKey: UiKeys.khataIntro,
    icon: Icons.menu_book_outlined,
    onTap: () => context.go(Routes.meKhata),
  );
}
