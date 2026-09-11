import 'package:fd_domain/fd_domain.dart';

import 'media_queue.dart';

final class MediaFileMissing implements Exception {
  const MediaFileMissing(this.evidenceId);

  final EventId evidenceId;

  @override
  String toString() => 'MediaFileMissing($evidenceId)';
}

abstract interface class MediaGateway {
  // Uploads the file, resuming at media.uploadUrl when the server still has it. Calls
  // onCreated with a new upload URL before sending any bytes. Throws SyncFailure when the
  // upload can't go on now, and MediaFileMissing when the file no longer exists.
  Future<void> upload(
    PendingMedia media, {
    required Future<void> Function(Uri uploadUrl) onCreated,
  });
}
