import 'package:fd_domain/fd_domain.dart';

final class PendingMedia {
  const PendingMedia({
    required this.evidenceId,
    required this.path,
    this.uploadUrl,
  });

  // The evidence_added event's id (decision P1a-6).
  final EventId evidenceId;
  final String path;

  // Set once the server created the upload; kept so the next run resumes (plan §4.3).
  final Uri? uploadUrl;
}

abstract interface class MediaQueue {
  // Oldest first.
  Future<List<PendingMedia>> pendingMedia({required int limit});

  Future<void> rememberUploadUrl(EventId evidenceId, Uri uploadUrl);

  Future<void> markUploaded(EventId evidenceId);

  // The file is gone, so it can never upload; it leaves the queue instead of blocking it.
  Future<void> markMissing(EventId evidenceId);

  // Deletes the files of photos the server already has, and returns how many (flows §15:
  // storage full, "offer to clear synced images"). Their rows stay, as the record.
  Future<int> purgeUploadedFiles();
}
