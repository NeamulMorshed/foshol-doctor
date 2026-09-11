import 'dart:io';

import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_platform/fd_platform.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

// Evidence photos (plan §3.2): compressed to ~1024 px and EXIF-stripped before they're
// stored, in the files dir (never the cache: Android Go clears it). The raw camera file
// is deleted once the stripped copy exists.
final class FileEvidencePhotos implements EvidencePhotos {
  FileEvidencePhotos(this._platform);

  final FdPlatform _platform;

  @override
  Future<int> freeBytes() => _platform.freeBytes();

  @override
  Future<String> keep(String rawPath) async {
    final dir = Directory('${await _platform.filesDir()}/evidence');
    await dir.create(recursive: true);
    final target = '${dir.path}/${DateTime.now().microsecondsSinceEpoch}.jpg';
    try {
      final kept = await FlutterImageCompress.compressAndGetFile(
        rawPath,
        target,
        minWidth: 1024,
        minHeight: 1024,
        quality: 85,
        keepExif: false,
      );
      if (kept == null) throw StateError('could not compress the photo');
      return kept.path;
    } finally {
      // The raw camera file is never left behind, success or failure.
      final raw = File(rawPath);
      if (await raw.exists()) await raw.delete();
    }
  }

  @override
  Future<void> discard(String path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }
}
