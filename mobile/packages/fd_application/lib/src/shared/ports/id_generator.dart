import 'package:fd_domain/fd_domain.dart';

// Client-generated ids (PRD §17). UUIDv7 in production (plan §4.2).
abstract interface class IdGenerator {
  EventId newEventId();

  CaseId newCaseId();

  ProfileId newProfileId();

  FieldId newFieldId();
}
