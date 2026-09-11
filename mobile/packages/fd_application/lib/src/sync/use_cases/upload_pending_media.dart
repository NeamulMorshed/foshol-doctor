import '../ports/media_gateway.dart';
import '../ports/media_queue.dart';
import '../ports/sync_gateway.dart';

sealed class UploadOutcome {
  const UploadOutcome();
}

final class NothingToUpload extends UploadOutcome {
  const NothingToUpload();
}

final class Uploaded extends UploadOutcome {
  const Uploaded({required this.uploaded, this.missing = 0});

  final int uploaded;
  final int missing;
}

final class UploadUnavailable extends UploadOutcome {
  const UploadUnavailable(this.message, {required this.uploaded});

  final String message;
  final int uploaded;
}

// Uploads queued evidence files oldest first (plan §3.2). A new upload's URL is stored
// before any bytes go, so an interrupted upload resumes where it stopped.
final class UploadPendingMedia {
  const UploadPendingMedia({
    required this.queue,
    required this.gateway,
    this.batchSize = 20,
  });

  final MediaQueue queue;
  final MediaGateway gateway;
  final int batchSize;

  Future<UploadOutcome> call() async {
    final pending = await queue.pendingMedia(limit: batchSize);
    if (pending.isEmpty) return const NothingToUpload();

    var uploaded = 0;
    var missing = 0;
    for (final media in pending) {
      try {
        await gateway.upload(
          media,
          onCreated: (url) => queue.rememberUploadUrl(media.evidenceId, url),
        );
      } on MediaFileMissing {
        await queue.markMissing(media.evidenceId);
        missing++;
        continue;
      } on SyncFailure catch (failure) {
        return UploadUnavailable(failure.message, uploaded: uploaded);
      }
      await queue.markUploaded(media.evidenceId);
      uploaded++;
    }
    return Uploaded(uploaded: uploaded, missing: missing);
  }
}
