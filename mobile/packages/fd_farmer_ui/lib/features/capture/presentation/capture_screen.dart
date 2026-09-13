import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/pack_photo.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import '../../../src/platform/capture_camera.dart';
import 'capture_coach.dart';
import 'captured_photo.dart';

enum _Phase { checking, storageLow, starting, camera, denied }

class CaptureScreen extends ConsumerStatefulWidget {
  const CaptureScreen({super.key, this.request});

  final CaptureRequest? request;

  @override
  ConsumerState<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends ConsumerState<CaptureScreen> {
  // Warn before capture, not after (flows §15). A kept photo is ~200 KB; the margin is
  // for the database and the other apps on a 2 GB phone.
  static const lowStorageBytes = 50 * 1024 * 1024;

  late final CaptureCamera _camera;
  late final CaptureCoach _coach;
  var _phase = _Phase.checking;
  var _taking = false;

  @override
  void initState() {
    super.initState();
    _camera = ref.read(captureCameraProvider);
    _coach = CaptureCoach(now: ref.read(clockProvider).now);
    _checkStorage();
  }

  Future<void> _checkStorage() async {
    final free = await ref.read(evidencePhotosProvider).freeBytes();
    if (!mounted) return;
    if (free < lowStorageBytes) {
      setState(() => _phase = _Phase.storageLow);
      return;
    }
    await _startCamera();
  }

  Future<void> _startCamera() async {
    setState(() => _phase = _Phase.starting);
    final started = await _camera.start(_onFrame);
    if (!mounted) return;
    setState(
      () => _phase = started == CameraStart.started
          ? _Phase.camera
          : _Phase.denied,
    );
  }

  void _onFrame(LumaFrame frame) {
    if (!mounted ||
        _phase == _Phase.denied ||
        _taking ||
        !_coach.shouldAnalyse()) {
      return;
    }
    final problems = ref
        .read(frameQualityCheckProvider)
        .problems(
          luma: frame.bytes,
          width: frame.width,
          height: frame.height,
          rowStride: frame.rowStride,
        );
    final hint = _coach.onFrame(problems);
    setState(() {});
    if (hint != null) {
      final scope = SpokenScope.of(context);
      scope.voice.say(scope.line(hint));
    }
  }

  Future<void> _take() async {
    setState(() => _taking = true);
    final problems = _coach.problems;
    try {
      final raw = await _camera.takePicture();
      await _camera.stop();
      final kept = await ref.read(evidencePhotosProvider).keep(raw);
      if (!mounted) return;
      context.pushReplacement(
        problems.isEmpty ? Routes.diagnose : Routes.quality,
        extra: CapturedPhoto(
          path: kept,
          problems: problems,
          request: widget.request,
        ),
      );
    } catch (_) {
      // A disabled shutter with a spoken reason beats a rejected photo afterwards
      // (flows §5.2) — the same holds for a capture that failed outright: stay on
      // the camera and repeat whatever it's currently telling the farmer, rather
      // than trapping them with a dead shutter or a broken navigation.
      if (!mounted) return;
      final scope = SpokenScope.of(context);
      await scope.voice.say(scope.line(_coach.hintKey));
    } finally {
      if (mounted) setState(() => _taking = false);
    }
  }

  Future<void> _freeUpSpace() async {
    try {
      await ref.read(freeUpSpaceProvider)();
    } catch (_) {
      // Freeing space failed; open the camera anyway rather than getting stuck on
      // the storage warning (flows §5.2: nobody is trapped at the camera).
    }
    await _startCamera();
  }

  // No photo after all: the describe path, still linked to the case a "no change"
  // follow-up is checking again.
  void _describe() => context.pushReplacement(
    Routes.describe,
    extra: widget.request?.followsCaseId,
  );

  // No photo, and no describe path in this pack: what's lost, then a person and home.
  void _cantTakePhoto() {
    _camera.stop();
    setState(() => _phase = _Phase.denied);
  }

  @override
  void dispose() {
    _camera.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A pack without describe rules has no describe path to offer (flows §7).
    final canDescribe = ref.watch(activeCopyProvider).describe != null;
    final deniedLine = canDescribe
        ? UiKeys.captureDeniedDescribe
        : UiKeys.captureCameraDenied;
    return switch (_phase) {
      _Phase.checking => const Scaffold(body: SizedBox.expand()),
      _Phase.storageLow => SpokenScreen(
        key: const ValueKey('storage'),
        lines: const [UiKeys.captureStorageLow],
        body: ListView(
          children: [
            const FasolCard(
              tone: CardTone.gold,
              icon: Icons.sd_storage_outlined,
              speak: [UiKeys.captureStorageLow],
              child: SpokenText(UiKeys.captureStorageLow, speakOnTap: true),
            ),
            const SizedBox(height: FasolSize.actionGap),
            BigButton(
              key: const Key('clear-sent'),
              textKey: UiKeys.captureClearSent,
              icon: Icons.delete_sweep_outlined,
              onPressed: _freeUpSpace,
            ),
            const SizedBox(height: FasolSize.gap),
            BigButton(
              key: const Key('continue-anyway'),
              textKey: UiKeys.captureContinueAnyway,
              icon: Icons.photo_camera,
              primary: false,
              onPressed: _startCamera,
            ),
          ],
        ),
      ),
      _Phase.denied => SpokenScreen(
        key: const ValueKey('denied'),
        lines: [deniedLine],
        body: ListView(
          children: [
            FasolCard(
              tone: CardTone.warn,
              icon: Icons.no_photography_outlined,
              speak: [deniedLine],
              child: SpokenText(deniedLine, speakOnTap: true),
            ),
            const SizedBox(height: FasolSize.actionGap),
            if (canDescribe) ...[
              BigButton(
                key: const Key('describe-instead'),
                textKey: UiKeys.startDescribe,
                icon: Icons.list_alt,
                onPressed: _describe,
              ),
              const SizedBox(height: FasolSize.gap),
            ],
            BigButton(
              key: const Key('ask-person'),
              textKey: UiKeys.resultAskPerson,
              icon: Icons.call,
              primary: !canDescribe,
              onPressed: () => askAPerson(ref),
            ),
            const SizedBox(height: FasolSize.gap),
            BigButton(
              textKey: UiKeys.goHome,
              icon: Icons.home_outlined,
              primary: false,
              onPressed: () => context.go(Routes.home),
            ),
          ],
        ),
      ),
      _Phase.starting || _Phase.camera => SpokenScreen(
        key: const ValueKey('camera'),
        lines: [widget.request?.ask?.promptKey ?? UiKeys.captureShowLeaf],
        body: Column(
          children: [
            if (widget.request?.ask case final ask?) ...[
              _AskExample(ask),
              const SizedBox(height: FasolSize.gap),
            ],
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: ColoredBox(
                  color: Colors.black,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (_phase == _Phase.camera) _camera.preview(),
                      // Where the leaf goes.
                      Center(
                        child: FractionallySizedBox(
                          widthFactor: 0.8,
                          heightFactor: 0.6,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: Colors.white70,
                                width: 2.5,
                              ),
                              borderRadius: BorderRadius.circular(
                                FasolSize.buttonRadius,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: FasolSize.gap,
                        right: FasolSize.gap,
                        top: FasolSize.gap,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(
                              FasolSize.buttonRadius,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(FasolSize.gap),
                            child: SpokenText(
                              _coach.hintKey,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: FasolSize.pad),
            // The prototype's shutter (phase-1c decision P1c-6): round, an icon, and a
            // label TalkBack reads. The key stays on the wrapper for the tests.
            SizedBox.square(
              key: const Key('shutter'),
              dimension: 76,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  shape: const CircleBorder(),
                  padding: EdgeInsets.zero,
                  minimumSize: const Size.square(76),
                ),
                onPressed:
                    _phase == _Phase.camera && _coach.shutterEnabled && !_taking
                    ? _take
                    : null,
                child: Icon(
                  Icons.camera,
                  size: 36,
                  semanticLabel: SpokenScope.of(
                    context,
                  ).line(UiKeys.captureShutter).text,
                ),
              ),
            ),
            // Never trap someone at the camera (flows §5.2): the describe path
            // (phase-1b deviation 7), or, without describe rules, a person and home.
            TextButton(
              key: const Key('cant-take-photo'),
              onPressed: canDescribe ? _describe : _cantTakePhoto,
              child: const SpokenText(UiKeys.captureCant),
            ),
          ],
        ),
      ),
    };
  }
}

// The shot being asked for, with its example photograph (flows §5.5; phase-1b
// deviation 8).
class _AskExample extends ConsumerWidget {
  const _AskExample(this.ask);

  final EvidenceAsk ask;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final example = ref.watch(activeCopyProvider).imageUri(ask.exampleKey);
    return FasolCard(
      key: const Key('ask-example'),
      tone: CardTone.alt,
      speak: [ask.promptKey],
      child: Row(
        children: [
          if (example != null) ...[
            SizedBox(width: 96, child: PackPhotoFrame(example, height: 96)),
            const SizedBox(width: FasolSize.gap),
          ],
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SpokenText(UiKeys.askExample),
                SpokenText(ask.promptKey, speakOnTap: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
