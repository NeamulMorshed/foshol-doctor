import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_platform/fd_platform.dart';
import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import 'sync_graph.dart';

const _syncTask = 'fasol-sync';

// WorkManager's entry point: its own isolate and engine, where GeneratedPluginRegistrant
// has registered fd_platform too (P1b-3). Top-level and kept by the compiler.
@pragma('vm:entry-point')
void fasolBackgroundSync() {
  Workmanager().executeTask((_, _) async {
    WidgetsFlutterBinding.ensureInitialized();
    final graph = await SyncGraph.open(FdPlatform());
    try {
      await graph.run();
    } finally {
      await graph.close();
    }
    // A pass that stopped early left its work in the stores; the next run carries on.
    return true;
  });
}

// Sync is never a gate (plan global constraints). WorkManager runs it when the network is
// there: every 15 minutes, and soon after something new is written.
final class WorkmanagerSyncScheduler implements SyncTrigger {
  static const _periodic = 'fasol-sync-periodic';
  static const _soon = 'fasol-sync-soon';

  Future<void> start() async {
    await Workmanager().initialize(fasolBackgroundSync);
    await Workmanager().registerPeriodicTask(
      _periodic,
      _syncTask,
      frequency: const Duration(minutes: 15),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
    syncSoon();
  }

  // Several asks while one run waits for the network collapse into that run.
  @override
  void syncSoon() {
    Workmanager().registerOneOffTask(
      _soon,
      _syncTask,
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingWorkPolicy.keep,
    );
  }
}
