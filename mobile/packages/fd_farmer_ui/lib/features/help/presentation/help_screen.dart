import 'package:fd_application/fd_application.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/ui_keys.dart';

class HelpScreen extends ConsumerStatefulWidget {
  const HelpScreen({super.key});

  @override
  ConsumerState<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends ConsumerState<HelpScreen> {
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
          // A cold open on an already-enrolled phone does not also speak
          // helpConnected here (fix round 1): helpIntro already covers the
          // opening of this screen, and the connected FasolCard's own
          // speak/speakOnTap gives the farmer a repeat control if they want
          // to hear the connected line.
          (enrolled) {
            if (mounted) setState(() => _enrolled = enrolled);
          },
          // A sealed secret this device can't open (Task 11 review finding 2) is
          // not enrolled either: show the connect form rather than stick on the
          // blank loading state forever.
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
      final scope = SpokenScope.of(context);
      if (outcome is Connected) {
        ref.read(syncTriggerProvider).syncSoon();
        // Announced once, right when it happens (fix round 1) — not via
        // SpokenScreen.lines, which would replay the whole sequence (helpIntro
        // included) every time the enrolment state changes.
        scope.voice.say(scope.line(UiKeys.helpConnected));
      } else {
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

  // The call centre must never wait on the enrolment secret being read (F1): the intro
  // and call-centre button always render; only this section is blank while loading.
  Widget _enrolmentSection(BuildContext context) {
    final enrolled = _enrolled;
    if (enrolled == null) return const SizedBox.shrink();
    if (enrolled) {
      return const FasolCard(
        tone: CardTone.accent,
        icon: Icons.verified_outlined,
        speak: [UiKeys.helpConnected],
        child: SpokenText(UiKeys.helpConnected, speakOnTap: true),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
          primary: false,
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasNumber = ref.watch(activeCopyProvider).callCentre != null;
    return SpokenScreen(
      lines: const [UiKeys.helpIntro],
      body: ListView(
        children: [
          const FasolCard(
            icon: Icons.support_agent,
            speak: [UiKeys.helpIntro],
            child: SpokenText(UiKeys.helpIntro, speakOnTap: true),
          ),
          const SizedBox(height: FasolSize.actionGap),
          if (hasNumber)
            BigButton(
              key: const Key('call-centre'),
              textKey: UiKeys.helpCallCentre,
              icon: Icons.call,
              onPressed: () => askAPerson(ref),
            ),
          const SizedBox(height: 24),
          _enrolmentSection(context),
        ],
      ),
    );
  }
}
