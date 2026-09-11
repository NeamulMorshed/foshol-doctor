import 'apply_pulled_events.dart';
import 'push_pending_events.dart';
import 'upload_pending_media.dart';

final class SyncReport {
  const SyncReport({
    this.pushed = 0,
    this.deadLettered = 0,
    this.uploaded = 0,
    this.missingMedia = 0,
    this.pulled = 0,
    this.keptRaw = 0,
    this.unavailable,
  });

  final int pushed;
  final int deadLettered;
  final int uploaded;
  final int missingMedia;
  final int pulled;
  final int keptRaw;

  // Why the run stopped early; null when it finished.
  final String? unavailable;

  bool get complete => unavailable == null;
}

// One sync pass in plan §3.2 order: metadata first, then media, then pull. A step that
// can't reach the server ends the pass; the next pass starts again from the stores.
final class SyncNow {
  const SyncNow({
    required this.push,
    required this.upload,
    required this.pull,
    this.maxPushBatches = 20,
    this.maxUploadBatches = 10,
  });

  final PushPendingEvents push;
  final UploadPendingMedia upload;
  final ApplyPulledEvents pull;
  final int maxPushBatches;
  final int maxUploadBatches;

  Future<SyncReport> call() async {
    var pushed = 0;
    var deadLettered = 0;
    pushing:
    for (var n = 0; n < maxPushBatches; n++) {
      switch (await push()) {
        case NothingToPush():
          break pushing;
        case SyncUnavailable(:final message):
          return SyncReport(
            pushed: pushed,
            deadLettered: deadLettered,
            unavailable: message,
          );
        case Pushed(:final accepted, deadLettered: final dead):
          pushed += accepted;
          deadLettered += dead;
          // Only retryable rejections left: they wait for the next pass.
          if (accepted + dead == 0) break pushing;
      }
    }

    var uploaded = 0;
    var missing = 0;
    uploading:
    for (var n = 0; n < maxUploadBatches; n++) {
      switch (await upload()) {
        case NothingToUpload():
          break uploading;
        case UploadUnavailable(:final message, uploaded: final done):
          return SyncReport(
            pushed: pushed,
            deadLettered: deadLettered,
            uploaded: uploaded + done,
            missingMedia: missing,
            unavailable: message,
          );
        case Uploaded(uploaded: final done, missing: final gone):
          uploaded += done;
          missing += gone;
      }
    }

    final pulled = await pull();
    return SyncReport(
      pushed: pushed,
      deadLettered: deadLettered,
      uploaded: uploaded,
      missingMedia: missing,
      pulled: switch (pulled) {
        PulledUpToDate(:final stored) => stored,
        PullUnavailable() => 0,
      },
      keptRaw: switch (pulled) {
        PulledUpToDate(:final keptRaw) => keptRaw,
        PullUnavailable() => 0,
      },
      unavailable: switch (pulled) {
        PullUnavailable(:final message) => message,
        PulledUpToDate() => null,
      },
    );
  }
}
