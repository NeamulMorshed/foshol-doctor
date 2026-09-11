import 'package:flutter/material.dart';

import 'digits.dart';
import 'spoken_scope.dart';

// A calm backlog marker (flows §15): hidden when nothing waits; a tap says why.
class SyncBadge extends StatelessWidget {
  const SyncBadge({super.key, required this.waiting});

  static const lineKey = 'ui.sync.waiting';

  final int waiting;

  @override
  Widget build(BuildContext context) {
    if (waiting == 0) return const SizedBox.shrink();
    final scope = SpokenScope.of(context);
    return IconButton(
      key: const Key('sync-badge'),
      onPressed: () => scope.voice.say(scope.line(lineKey)),
      icon: Badge(
        label: Text(banglaDigits(waiting)),
        child: const Icon(Icons.cloud_upload_outlined),
      ),
    );
  }
}
