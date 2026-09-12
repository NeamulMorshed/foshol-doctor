import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'copy_scope.dart';
import 'providers.dart';
import 'router.dart';

class FasolApp extends ConsumerWidget {
  const FasolApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copy = ref.watch(activeCopyProvider);
    final voice = ref.watch(voiceProvider);
    return MaterialApp.router(
      theme: fasolTheme(),
      darkTheme: fasolTheme(brightness: Brightness.dark),
      debugShowCheckedModeBanner: false,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) =>
          CopyScope(copy: copy, voice: voice, child: child!),
    );
  }
}
