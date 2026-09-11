import 'package:fd_domain/fd_domain.dart';

// A kept photo, and what the quality check found wrong with it (empty when nothing).
final class CapturedPhoto {
  const CapturedPhoto({required this.path, required this.problems});

  final String path;
  final List<QualityProblem> problems;
}
