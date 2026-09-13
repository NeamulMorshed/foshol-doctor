import 'dart:async';

import 'package:flutter/widgets.dart';

// Every app open rebuilds the reminders from the events (plan §3.2): after the cold
// start's first frame, and each time the app comes back to the foreground. Never
// awaited and never thrown to the app, so a slow or failing plugin can't hold up a
// screen (F9); RebuildReminders runs one rebuild at a time (F7).
class RebuildOnResume extends StatefulWidget {
  const RebuildOnResume({
    super.key,
    required this.rebuild,
    required this.child,
  });

  final Future<Object?> Function() rebuild;
  final Widget child;

  @override
  State<RebuildOnResume> createState() => _RebuildOnResumeState();
}

class _RebuildOnResumeState extends State<RebuildOnResume> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _rebuild);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _rebuild();
    });
  }

  void _rebuild() {
    unawaited(
      Future.sync(widget.rebuild).then<void>((_) {}, onError: (Object _) {}),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
