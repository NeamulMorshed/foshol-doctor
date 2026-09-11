import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/features/capture/presentation/capture_coach.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;
  late CaptureCoach coach;

  void pass(Duration d) => now = now.add(d);

  setUp(() {
    now = DateTime.utc(2026, 9, 28, 8);
    coach = CaptureCoach(now: () => now);
  });

  test('before any frame: the leaf instruction, and no shutter', () {
    expect(coach.hintKey, UiKeys.captureShowLeaf);
    expect(coach.shutterEnabled, isFalse);
  });

  test('a usable frame says ready and enables the shutter', () {
    expect(coach.onFrame(const []), UiKeys.captureReady);
    expect(coach.shutterEnabled, isTrue);
  });

  test('one correction at a time, worst first', () {
    expect(
      coach.onFrame(const [QualityProblem.tooDark, QualityProblem.blurry]),
      UiKeys.captureMoreLight,
    );
    expect(coach.shutterEnabled, isFalse);
  });

  test('the same correction is not repeated', () {
    coach.onFrame(const [QualityProblem.tooDark]);
    pass(const Duration(seconds: 5));
    expect(coach.onFrame(const [QualityProblem.tooDark]), isNull);
  });

  test('a new correction waits for a pause after the last one', () {
    coach.onFrame(const [QualityProblem.tooDark]);
    pass(const Duration(seconds: 1));
    expect(coach.onFrame(const [QualityProblem.glare]), isNull);
    pass(const Duration(seconds: 2));
    expect(
      coach.onFrame(const [QualityProblem.glare]),
      UiKeys.captureLessGlare,
    );
  });

  test('after eight unusable seconds the shutter unlocks', () {
    coach.onFrame(const [QualityProblem.blurry]);
    pass(const Duration(seconds: 7));
    coach.onFrame(const [QualityProblem.blurry]);
    expect(coach.shutterEnabled, isFalse);
    pass(const Duration(seconds: 1));
    expect(coach.shutterEnabled, isTrue);
  });

  test('frames are analysed a few times a second, not all of them', () {
    expect(coach.shouldAnalyse(), isTrue);
    pass(const Duration(milliseconds: 100));
    expect(coach.shouldAnalyse(), isFalse);
    pass(const Duration(milliseconds: 60));
    expect(coach.shouldAnalyse(), isTrue);
  });
}
