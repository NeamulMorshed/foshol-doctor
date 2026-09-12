import 'dart:io';

// Where a built pack's files are read from (decision P1b-4). The baseline is read in
// place from app assets (plan §4.4), through a source farmer_app provides; installed
// updates live in a directory.
abstract interface class PackSource {
  Future<String> readString(String path);

  // Where the player finds a clip the pack lists, e.g. audio/<sha256>.opus.
  Uri audioUri(String path);

  // Where a screen finds a Gallery photo the pack lists, e.g. images/<sha256>.jpg.
  Uri imageUri(String path);
}

final class DirectoryPackSource implements PackSource {
  DirectoryPackSource(this.root);

  final Directory root;

  @override
  Future<String> readString(String path) =>
      File('${root.path}/$path').readAsString();

  @override
  Uri audioUri(String path) => Uri.file('${root.path}/$path');

  @override
  Uri imageUri(String path) => Uri.file('${root.path}/$path');
}
