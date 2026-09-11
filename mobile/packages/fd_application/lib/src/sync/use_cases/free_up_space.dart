import '../ports/media_queue.dart';

final class FreeUpSpace {
  const FreeUpSpace({required this.queue});

  final MediaQueue queue;

  // Photos the server has; nothing that waits to upload is touched.
  Future<int> call() => queue.purgeUploadedFiles();
}
