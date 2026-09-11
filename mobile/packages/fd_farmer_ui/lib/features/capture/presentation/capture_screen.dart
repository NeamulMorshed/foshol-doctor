import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/ask_a_person.dart';
import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import '../../../src/platform/capture_camera.dart';
import 'capture_coach.dart';
import 'captured_photo.dart';

enum _Phase { checking, storageLow, starting, camera, denied }

class CaptureScreen extends ConsumerStatefulWidget {
  const CaptureScreen({super.key});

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
    if (!mounted || _taking || !_coach.shouldAnalyse()) return;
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
        extra: CapturedPhoto(path: kept, problems: problems),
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

  @override
  void dispose() {
    _camera.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => switch (_phase) {
    _Phase.checking => const Scaffold(body: SizedBox.expand()),
    _Phase.storageLow => SpokenScreen(
      key: const ValueKey('storage'),
      lines: const [UiKeys.captureStorageLow],
      body: ListView(
        children: [
          const SpokenText(UiKeys.captureStorageLow, speakOnTap: true),
          const SizedBox(height: 24),
          BigButton(
            key: const Key('clear-sent'),
            textKey: UiKeys.captureClearSent,
            icon: Icons.delete_sweep_outlined,
            onPressed: _freeUpSpace,
          ),
          const SizedBox(height: 12),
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
      lines: const [UiKeys.captureCameraDenied],
      body: ListView(
        children: [
          const SpokenText(UiKeys.captureCameraDenied, speakOnTap: true),
          const SizedBox(height: 24),
          BigButton(
            key: const Key('ask-person'),
            textKey: UiKeys.resultAskPerson,
            icon: Icons.call,
            onPressed: () => askAPerson(ref),
          ),
          const SizedBox(height: 12),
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
      lines: const [UiKeys.captureShowLeaf],
      body: Column(
        children: [
          Expanded(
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
                        border: Border.all(color: Colors.white, width: 3),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 8,
                  right: 8,
                  top: 8,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: SpokenText(
                        _coach.hintKey,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          BigButton(
            key: const Key('shutter'),
            textKey: UiKeys.captureShutter,
            icon: Icons.camera,
            onPressed:
                _phase == _Phase.camera && _coach.shutterEnabled && !_taking
                ? _take
                : null,
          ),
          // Never trap someone at the camera (flows §5.2). The Phase 2 describe path
          // replaces Help here.
          TextButton(
            key: const Key('cant-take-photo'),
            onPressed: () => context.go(Routes.help),
            child: const SpokenText(UiKeys.captureCant),
          ),
        ],
      ),
    ),
  };
}
