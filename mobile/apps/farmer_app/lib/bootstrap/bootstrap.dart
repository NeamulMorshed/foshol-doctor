import 'package:fd_content/fd_content.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_platform/fd_platform.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'asset_pack_source.dart';
import 'config.dart';
import 'pack_voice.dart';
import 'platform_dialer.dart';

// The composition root: the only place that knows which adapter backs which port
// (amendment-01 rev 2 §3.1). Later tasks add their bindings here.
Future<Widget> bootstrap() async {
  final platform = FdPlatform();
  final shelf = await PackShelf.open([
    AssetPackSource(rootBundle, 'assets/packs/baseline'),
  ], appVersion: AppConfig.appVersion);
  final catalogue = PackCatalogue(shelf);
  final copy = (await catalogue.forVersion(catalogue.activeVersion))!;

  return ProviderScope(
    overrides: [
      catalogueProvider.overrideWithValue(catalogue),
      activeCopyProvider.overrideWithValue(copy),
      voiceProvider.overrideWithValue(
        PackVoice(
          platform: platform,
          speaksPlaceholders: AppConfig.speaksPlaceholders,
        ),
      ),
      dialerProvider.overrideWithValue(PlatformDialer(platform)),
    ],
    child: const FasolApp(),
  );
}
