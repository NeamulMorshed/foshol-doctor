import 'spoken_line.dart';

// Plays lines. farmer_app provides it (phase-1b decision P1b-14).
abstract interface class Voice {
  // Completes when the line has finished. False when it couldn't be sounded, so the
  // screen shows the "sound not available" marker (flows §15).
  Future<bool> say(SpokenLine line);

  Future<void> stop();
}
