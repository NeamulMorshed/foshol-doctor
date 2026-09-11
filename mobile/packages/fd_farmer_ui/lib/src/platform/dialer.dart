// "Ask a person" in Phase 1: the call centre, dialled without a network
// (phase-1b decision P1b-10). farmer_app provides it.
abstract interface class Dialer {
  Future<void> dial(String number);
}
