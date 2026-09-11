import 'dart:async';

import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../src/app/providers.dart';

// The calm backlog marker (flows §15), refreshed while it's on screen.
class SyncStatusBadge extends ConsumerStatefulWidget {
  const SyncStatusBadge({super.key});

  @override
  ConsumerState<SyncStatusBadge> createState() => _SyncStatusBadgeState();
}

class _SyncStatusBadgeState extends ConsumerState<SyncStatusBadge> {
  static const refreshEvery = Duration(seconds: 15);

  Timer? _timer;
  var _waiting = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(refreshEvery, (_) => _load());
  }

  Future<void> _load() async {
    final waiting = await ref.read(syncBacklogProvider).waiting();
    if (mounted && waiting != _waiting) setState(() => _waiting = waiting);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SyncBadge(waiting: _waiting);
}
