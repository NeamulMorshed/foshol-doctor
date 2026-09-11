import 'package:fd_domain/fd_domain.dart';

import '../../../src/app/ui_keys.dart';

// Confidence as a picture plus spoken words, never a number (PRD §10.6).
int bandDots(ConfidenceBand band) => switch (band) {
  ConfidenceBand.verySure => 4,
  ConfidenceBand.fairlySure => 3,
  ConfidenceBand.unsure => 2,
  ConfidenceBand.dontKnow => 0,
};

String bandKey(ConfidenceBand band) => switch (band) {
  ConfidenceBand.verySure => UiKeys.bandVerySure,
  ConfidenceBand.fairlySure => UiKeys.bandFairlySure,
  ConfidenceBand.unsure => UiKeys.bandUnsure,
  ConfidenceBand.dontKnow => UiKeys.bandDontKnow,
};
