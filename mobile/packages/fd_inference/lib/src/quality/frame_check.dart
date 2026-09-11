import 'dart:typed_data';

import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';

import 'frame_quality.dart';

// Blur, darkness and glare on a downscaled grid (spike S1). The thresholds are
// provisional: they come from the emulator, and S1 on the day-1 phones tunes them.
final class LaplacianFrameCheck implements FrameQualityCheck {
  const LaplacianFrameCheck({
    this.minSharpness = 40,
    this.minLuma = 55,
    this.maxGlare = 0.10,
    this.step = 4,
  });

  final double minSharpness;
  final double minLuma;
  final double maxGlare;
  final int step;

  // Worst first: fix the light before the focus (flows §5.2, one correction at a time).
  @override
  List<QualityProblem> problems({
    required Uint8List luma,
    required int width,
    required int height,
    required int rowStride,
  }) {
    final q = FrameQuality.measure(
      LumaPlane(
        bytes: luma,
        width: width,
        height: height,
        rowStride: rowStride,
      ),
      step: step,
    );
    return [
      if (q.meanLuma < minLuma) QualityProblem.tooDark,
      if (q.glareFraction > maxGlare) QualityProblem.glare,
      if (q.sharpness < minSharpness) QualityProblem.blurry,
    ];
  }
}
