import 'dart:async';

import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'copy_scope.dart';
import 'providers.dart';
import 'router.dart';

class FasolApp extends ConsumerStatefulWidget {
  const FasolApp({super.key});

  @override
  ConsumerState<FasolApp> createState() => _FasolAppState();
}

class _FasolAppState extends ConsumerState<FasolApp> {
  StreamSubscription<CaseId>? _taps;

  @override
  void initState() {
    super.initState();
    final taps = ref.read(followUpTapsProvider);
    _taps = taps.taps.listen(_open);
    // The notification that launched the app, once the router is up.
    taps.launchedWith().then((caseId) {
      if (caseId != null && mounted) _open(caseId);
    }, onError: (Object _) {});
  }

  void _open(CaseId caseId) =>
      ref.read(routerProvider).push(Routes.followUp(caseId));

  @override
  void dispose() {
    _taps?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
