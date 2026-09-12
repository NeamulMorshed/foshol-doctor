import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'spoken_scope.dart';
import 'spoken_text.dart';
import 'tokens.dart';
import 'voice.dart';

// Every screen is one of these: its lines play in order on entry, a repeat button is
// always visible, and a line that couldn't sound shows the marker (flows §15).
class SpokenScreen extends StatefulWidget {
  const SpokenScreen({
    super.key,
    required this.lines,
    required this.body,
    this.actions = const [],
  });

  static const soundUnavailableKey = 'ui.common.sound_unavailable';

  // The repeat button's label, for TalkBack and a long press.
  static const repeatKey = 'ui.common.repeat';

  // Keys, spoken in order.
  final List<String> lines;
  final Widget body;

  // Status beside the repeat button, such as the sync badge.
  final List<Widget> actions;

  @override
  State<SpokenScreen> createState() => _SpokenScreenState();
}

class _SpokenScreenState extends State<SpokenScreen> {
  Voice? _voice;
  var _silent = false;

  // Bumped to cancel a sequence in flight (repeat, new lines, or leaving the screen).
  var _run = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _speak());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _voice = SpokenScope.of(context).voice;
  }

  @override
  void didUpdateWidget(SpokenScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.lines, widget.lines)) _speak();
  }

  Future<void> _speak() async {
    if (!mounted) return;
    final scope = SpokenScope.of(context);
    final run = ++_run;
    await scope.voice.stop();
    var silent = false;
    for (final key in widget.lines) {
      if (!mounted || run != _run) return;
      if (!await scope.voice.say(scope.line(key))) silent = true;
    }
    if (mounted && run == _run) setState(() => _silent = silent);
  }

  @override
  void dispose() {
    _run++;
    _voice?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = SpokenScope.of(context);
    final c = FasolColors.of(context);
    return Scaffold(
      appBar: AppBar(
        actions: [
          ...widget.actions,
          if (_silent)
            Row(
              key: const Key('sound-unavailable'),
              children: [
                Icon(Icons.volume_off, color: c.warnText),
                const SizedBox(width: 4),
                SpokenText(
                  SpokenScreen.soundUnavailableKey,
                  style: TextStyle(color: c.warnText),
                ),
              ],
            ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: IconButton(
              key: const Key('repeat'),
              tooltip: scope.line(SpokenScreen.repeatKey).text,
              iconSize: 28,
              style: IconButton.styleFrom(
                backgroundColor: c.accentSoft,
                foregroundColor: c.accentStrong,
                minimumSize: const Size.square(FasolSize.tap),
              ),
              icon: const Icon(Icons.replay),
              onPressed: _speak,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(FasolSize.pad),
          child: widget.body,
        ),
      ),
    );
  }
}
