import 'package:fd_application/fd_application.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// The answer the result screen shows. In memory only: the case itself is in the event
// store, and khata (Phase 3) reads it back from there.
final currentDiagnosisProvider =
    NotifierProvider<CurrentDiagnosis, PhotoDiagnosed?>(CurrentDiagnosis.new);

class CurrentDiagnosis extends Notifier<PhotoDiagnosed?> {
  @override
  PhotoDiagnosed? build() => null;

  void set(PhotoDiagnosed diagnosis) => state = diagnosis;
}
