// Asks for a sync as soon as the network allows (plan §3.2). farmer_app binds WorkManager;
// the screen never waits for it.
abstract interface class SyncTrigger {
  void syncSoon();
}
