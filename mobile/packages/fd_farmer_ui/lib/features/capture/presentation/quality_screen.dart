import 'dart:io';

import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../src/app/providers.dart';
import '../../../src/app/router.dart';
import '../../../src/app/ui_keys.dart';
import 'capture_coach.dart';
import 'captured_photo.dart';

// The post-capture check (flows §5.2): show the photo back, say what was wrong in one
// sentence, offer "retake" and "use anyway". The second option must exist.
class QualityScreen extends ConsumerWidget {
  const QualityScreen({super.key, required this.photo});

  final CapturedPhoto photo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wrong = problemKey(photo.problems.first);
    return SpokenScreen(
      lines: [wrong],
      body: ListView(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(
              File(photo.path),
              height: 280,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox(
                height: 280,
                child: Icon(Icons.image_not_supported_outlined, size: 64),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SpokenText(
            wrong,
            style: Theme.of(context).textTheme.titleLarge,
            speakOnTap: true,
          ),
          const SizedBox(height: 24),
          BigButton(
            key: const Key('retake'),
            textKey: UiKeys.qualityRetake,
            icon: Icons.replay,
            onPressed: () async {
              await ref.read(evidencePhotosProvider).discard(photo.path);
              if (context.mounted) context.pushReplacement(Routes.capture);
            },
          ),
          const SizedBox(height: 12),
          BigButton(
            key: const Key('use-anyway'),
            textKey: UiKeys.qualityUseAnyway,
            icon: Icons.check,
            primary: false,
            onPressed: () =>
                context.pushReplacement(Routes.diagnose, extra: photo),
          ),
        ],
      ),
    );
  }
}
