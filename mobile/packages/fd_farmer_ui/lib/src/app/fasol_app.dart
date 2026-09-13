import 'dart:async';

import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'copy_scope.dart';
import 'providers.dart';
import 'router.dart';

// Where the router is: a pushed route's own location when the top match is imperative,
// since go_router's `uri` leaves those out. Empty until the first route is parsed, which
// a notification tap can beat: it must not throw inside the taps listener (F9).
@visibleForTesting
String currentLocation(RouteMatchList configuration) {
  if (configuration.matches.isEmpty) return configuration.uri.path;
  final last = configuration.matches.last;
  return last is ImperativeRouteMatch
      ? last.matchedLocation
      : configuration.uri.path;
}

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

  // `launchedWith()` and `taps` can both deliver the same notification (a real
  // implementation isn't guaranteed to fire only one), and a repeated tap on the same
  // notification arrives on `taps` again — either would otherwise stack a second
  // FollowUpScreen (F1). Skip the push when that case's follow-up is already the top
  // route.
  void _open(CaseId caseId) {
    final router = ref.read(routerProvider);
    final target = Routes.followUp(caseId);
    if (currentLocation(router.routerDelegate.currentConfiguration) == target) {
      return;
    }
    router.push(target);
  }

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
