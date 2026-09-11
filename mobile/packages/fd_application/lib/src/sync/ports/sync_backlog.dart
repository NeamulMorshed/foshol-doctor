// What's waiting to go: events the server hasn't accepted, plus photos not yet uploaded
// (flows §15: "visible, calm, non-urgent").
abstract interface class SyncBacklog {
  Future<int> waiting();
}
