import 'package:fd_application/testing.dart';
import 'package:fd_port_contracts/fd_port_contracts.dart';

void main() {
  caseEventStoreContract('InMemoryCaseEventStore', () async {
    final store = InMemoryCaseEventStore();
    return (store: store, outbox: store);
  });

  pulledEventStoreContract('InMemoryCaseEventStore', () async {
    final store = InMemoryCaseEventStore();
    return (store: store, outbox: store, pulled: store);
  });

  mediaQueueContract('InMemoryCaseEventStore', () async {
    final store = InMemoryCaseEventStore();
    return (store: store, media: store);
  });

  profileStoreContract(
    'InMemoryProfileStore',
    () async => InMemoryProfileStore(),
  );

  syncBacklogContract('InMemoryCaseEventStore', () async {
    final store = InMemoryCaseEventStore();
    return (store: store, outbox: store, media: store, backlog: store);
  });
}
