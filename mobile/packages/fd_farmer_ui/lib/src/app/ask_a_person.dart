import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';

// "Ask a person" is present at every confidence level (plan global constraints). In
// Phase 1 it dials the call centre (P1b-10); Phase 2 opens the escalation ladder.
Future<void> askAPerson(WidgetRef ref) async {
  final number = ref.read(activeCopyProvider).callCentre;
  if (number != null) await ref.read(dialerProvider).dial(number);
}
