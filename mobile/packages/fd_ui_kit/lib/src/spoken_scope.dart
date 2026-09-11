import 'package:flutter/widgets.dart';

import 'spoken_line.dart';
import 'voice.dart';

typedef LineLookup = SpokenLine? Function(String key);

// Hands the kit its copy and its voice. fd_farmer_ui fills the lookup from the pack
// (the kit can't see fd_application, plan §3.1).
class SpokenScope extends InheritedWidget {
  const SpokenScope({
    super.key,
    required this.lookup,
    required this.voice,
    required super.child,
  });

  final LineLookup lookup;
  final Voice voice;

  static SpokenScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SpokenScope>();
    assert(scope != null, 'no SpokenScope above this widget');
    return scope!;
  }

  // An unknown key shows itself and can't sound. The pack test (Task 6) keeps that from
  // shipping.
  SpokenLine line(String key) => lookup(key) ?? SpokenLine(key: key, text: key);

  @override
  bool updateShouldNotify(SpokenScope oldWidget) =>
      oldWidget.lookup != lookup || oldWidget.voice != voice;
}
