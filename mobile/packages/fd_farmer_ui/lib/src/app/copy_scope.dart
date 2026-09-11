import 'package:fd_application/fd_application.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/widgets.dart';

// Feeds a pack's copy to the UI kit. The app wraps everything in the active pack's copy;
// a case's screens wrap themselves in the copy of the pack the case opened with.
class CopyScope extends StatelessWidget {
  const CopyScope({
    super.key,
    required this.copy,
    required this.voice,
    required this.child,
  });

  final PackCopy copy;
  final Voice voice;
  final Widget child;

  @override
  Widget build(BuildContext context) => SpokenScope(
    lookup: (key) => switch (copy.line(key)) {
      null => null,
      final line => SpokenLine(
        key: key,
        text: line.text,
        audio: line.audioUri,
        placeholder: line.placeholderAudio,
      ),
    },
    voice: voice,
    child: child,
  );
}
