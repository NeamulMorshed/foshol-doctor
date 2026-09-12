import 'package:fd_content/fd_content.dart';
import 'package:flutter/services.dart';

// The baseline pack, read in place from the app's assets (plan §4.4).
final class AssetPackSource implements PackSource {
  AssetPackSource(this.bundle, this.root);

  final AssetBundle bundle;
  final String root;

  @override
  Future<String> readString(String path) => bundle.loadString('$root/$path');

  @override
  Uri audioUri(String path) => Uri(scheme: 'asset', path: '$root/$path');

  @override
  Uri imageUri(String path) => Uri(scheme: 'asset', path: '$root/$path');
}
