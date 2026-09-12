import 'package:fd_domain/fd_domain.dart';

import '../../../src/app/ui_keys.dart';

// Confidence as a picture plus spoken words, never a number (PRD §10.6). Three dots
// (phase-1c decision P1c-3); "don't know" fills none.
int bandDots(ConfidenceBand band) => switch (band) {
  ConfidenceBand.verySure => 3,
  ConfidenceBand.fairlySure => 2,
  ConfidenceBand.unsure => 1,
  ConfidenceBand.dontKnow => 0,
};

String bandKey(ConfidenceBand band) => switch (band) {
  ConfidenceBand.verySure => UiKeys.bandVerySure,
  ConfidenceBand.fairlySure => UiKeys.bandFairlySure,
  ConfidenceBand.unsure => UiKeys.bandUnsure,
  ConfidenceBand.dontKnow => UiKeys.bandDontKnow,
};
