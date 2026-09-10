final class EventOrderKey {
  const EventOrderKey({required this.eventId, this.serverSeq, this.deviceSeq});

  final String eventId;
  final int? serverSeq;
  final int? deviceSeq;
}

List<T> orderForProjection<T>(
  Iterable<T> events,
  EventOrderKey Function(T) keyOf,
) {
  final keyed = [for (final e in events) (e, keyOf(e))];
  for (final (_, k) in keyed) {
    if (k.serverSeq == null && k.deviceSeq == null) {
      throw StateError(
        'event ${k.eventId} has neither server_seq nor device_seq',
      );
    }
  }
  keyed.sort((a, b) {
    final (ka, kb) = (a.$2, b.$2);
    final aSynced = ka.serverSeq != null;
    final bSynced = kb.serverSeq != null;
    if (aSynced != bSynced) return aSynced ? -1 : 1;
    final primary = aSynced
        ? ka.serverSeq!.compareTo(kb.serverSeq!)
        : ka.deviceSeq!.compareTo(kb.deviceSeq!);
    return primary != 0 ? primary : ka.eventId.compareTo(kb.eventId);
  });
  return [for (final (e, _) in keyed) e];
}
