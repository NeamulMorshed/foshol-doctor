import 'package:fd_domain/fd_domain.dart';

abstract interface class IdGenerator {
  // UUIDv7 in production (plan §4.2).
  EventId newEventId();
}
