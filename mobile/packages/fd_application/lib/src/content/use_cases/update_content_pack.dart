import 'package:fd_domain/fd_domain.dart';

import '../../sync/ports/sync_gateway.dart';
import '../ports/content_updates.dart';
import '../ports/pack_installer.dart';

sealed class PackUpdateOutcome {
  const PackUpdateOutcome();
}

final class NoPackUpdate extends PackUpdateOutcome {
  const NoPackUpdate();
}

final class PackStaged extends PackUpdateOutcome {
  const PackStaged(this.contentVersion, {required this.downloadedBytes});

  final String contentVersion;

  // Against the 3 MB incremental budget (PRD §19).
  final int downloadedBytes;
}

final class PackRejected extends PackUpdateOutcome {
  const PackRejected(this.reason);

  final String reason;
}

final class PackUpdateUnavailable extends PackUpdateOutcome {
  const PackUpdateUnavailable(this.message);

  final String message;
}

// Brings the newest signed pack onto the device (plan §4.3–4.4). The signature is checked
// before the manifest is parsed; only files no installed pack has are downloaded; the
// pack is staged for the next app start (decision P1b-18).
final class UpdateContentPack {
  const UpdateContentPack({
    required this.updates,
    required this.installer,
    required this.appVersion,
  });

  final ContentUpdates updates;
  final PackInstaller installer;
  final String appVersion;

  Future<PackUpdateOutcome> call() async {
    try {
      final offer = await updates.latest(appVersion: appVersion);
      if (offer == null || await installer.isInstalled(offer.contentVersion)) {
        return const NoPackUpdate();
      }
      final manifest = await installer.verify(offer);
      if (manifest == null || manifest.contentVersion != offer.contentVersion) {
        return const PackRejected('the manifest signature does not verify');
      }
      if (compareVersions(manifest.minAppVersion, appVersion) > 0) {
        return PackRejected(
          'needs app ${manifest.minAppVersion}, this app is $appVersion',
        );
      }
      var downloaded = 0;
      for (final file in manifest.files) {
        if (await installer.reuse(manifest.contentVersion, file)) continue;
        final bytes = await updates.file(file.sha256);
        if (!await installer.put(manifest.contentVersion, file, bytes)) {
          return PackRejected('${file.path} does not match its sha256');
        }
        downloaded += bytes.length;
      }
      await installer.commit(manifest.contentVersion, offer);
      return PackStaged(manifest.contentVersion, downloadedBytes: downloaded);
    } on SyncFailure catch (failure) {
      return PackUpdateUnavailable(failure.message);
    }
  }
}
