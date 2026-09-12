import 'dart:io';

import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';
import 'ui_keys.dart';

// How the app shows a pack photo: an asset: URI from the baseline in the app's assets,
// a file: URI from an installed update (like CopyLine.audioUri). The whole photo, never
// cropped (phase-2a decision P2a-8).
Widget packPhoto(Uri uri) {
  final ImageProvider image = uri.scheme == 'asset'
      ? AssetImage(uri.path)
      : FileImage(File.fromUri(uri));
  return Image(
    image: image,
    fit: BoxFit.contain,
    gaplessPlayback: true,
    errorBuilder: (_, _, _) =>
        const Center(child: Icon(Icons.image_not_supported_outlined, size: 48)),
  );
}

// A pack photo on a quiet, rounded frame, labelled for TalkBack. With no height it
// fills its parent (the Gallery); with one, it's that tall (the details page).
class PackPhotoFrame extends ConsumerWidget {
  const PackPhotoFrame(this.uri, {super.key, this.height});

  final Uri uri;
  final double? height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = FasolColors.of(context);
    return Semantics(
      image: true,
      label: SpokenScope.of(context).line(UiKeys.galleryPhoto).text,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(FasolSize.cardRadius),
        child: ColoredBox(
          color: c.surfaceAlt,
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: ref.watch(packPhotoProvider)(uri),
          ),
        ),
      ),
    );
  }
}
