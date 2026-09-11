import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:uuid/uuid.dart';

// UUIDv7 for every client id (plan §4.2, PRD §17).
final class UuidV7Ids implements IdGenerator {
  static const _uuid = Uuid();

  @override
  EventId newEventId() => EventId(_uuid.v7());

  @override
  CaseId newCaseId() => CaseId(_uuid.v7());

  @override
  ProfileId newProfileId() => ProfileId(_uuid.v7());

  @override
  FieldId newFieldId() => FieldId(_uuid.v7());
}
